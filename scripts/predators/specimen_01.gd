extends CharacterBody2D

signal caught
## Contact with the player. The encounter decides whether it lands and calls begin_strike_recovery() or confirm_catch().
signal struck_player
signal sleep_activity(kind: String, origin: Vector2, intensity: float, minute: float)
signal state_changed(state_name: String)
## One of its own footsteps, for the player's hearing and the map.
signal footstep(origin: Vector2, radius: float)

enum State { PATROL, INVESTIGATE, CHASE, SEARCH, RETURN_TO_PATROL }

const Navigation = preload("res://scripts/predators/bunker_navigation.gd")
const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")
const Target = preload("res://scripts/combat/combat_target.gd")
const Memory = preload("res://scripts/predators/predator_memory.gd")
const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")
const SIGHT_BLOCKERS := 1
const CONTACT_BLOCKERS := 1 | 16
const SLEEP_SLICE := 0.5
const FINAL_APPROACH_DISTANCE := 24.0
const ROUTE_REFRESH_DISTANCE := 15.0
const NOISE_POSITION_GRID := Vector2(24, 24)
const SEARCH_OFFSETS := [Vector2(48, 0), Vector2(0, 48), Vector2(-48, 0), Vector2(0, -48)]

@export var patrol_speed := 85.0
@export var chase_speed := 221.0
## The specimen is blind. It senses the player by smell (here) and by sound (`hear_noise`).
## Unobstructed distance at which it smells the player. Walls, glass, and closed doors block it.
@export var smell_radius: float = 90.0
## Walkable distance (closed doors block it) at which it smells a bleeding player.
@export var bleed_smell_radius: float = 420.0
@export var hearing_radius := 340.0
## Its own footsteps, as noise the player can hear: seconds between steps and noise radius while walking or charging.
@export_range(0.1, 2.0, 0.05) var step_interval: float = 0.5
@export_range(0.1, 2.0, 0.05) var chase_step_interval: float = 0.3
@export var step_noise_radius: float = 170.0
@export var chase_step_noise_radius: float = 300.0
@export var investigation_duration := 5.0
@export var search_duration := 7.0
@export var target_memory_duration := 2.0
@export var detection_interval := 0.10
@export_range(1.0, 720.0, 1.0) var memory_half_life_minutes := 90.0
## Seconds the specimen stands still after a landed hit, giving the player a window to flee.
@export_range(0.0, 5.0, 0.05) var strike_recovery_seconds: float = 1.2

var state := State.PATROL:
	set(value):
		if state != value:
			state = value
			state_changed.emit(State.keys()[state])
var facing := Vector2.LEFT
## True while the specimen smells the player (exact position known).
var player_sensed := false
var has_last_known := false
var last_known_position := Vector2.ZERO
var destination := Vector2.ZERO

var _navigation := Navigation.new()
var _memory := Memory.new()
var _clock: Callable
var _decision_rng := RandomNumberGenerator.new()
var _decision := "patrol schedule"
var _route_start := Vector2.ZERO
var _route_outcome_recorded := false
var _last_sighting_sector := Vector2.ZERO
var _player: CharacterBody2D
var _bunker: Node2D
var _walls: Node2D
var _doors: Array[Node] = []
var _patrol: Array[Vector2] = []
var _patrol_index := 0
var _patrol_pause := 0.0
var _detection_in := 0.0
var _time_without_sight := 0.0
var _remaining := 0.0
var _route := PackedVector2Array()
var _next := 0
var _route_dirty := false
var _search_step := 0
var _search_anchor := Vector2.ZERO
var _debug := false
var _reveal_override := false
var _silhouette_has_sight := false
var _unshaded_material: CanvasItemMaterial
var _caught := false
var _strike_recovery: float = 0.0
var _until_step: float = 0.0
var _player_health: Node
var _player_combat: Node
## Light level at which the silhouette is drawn at full strength; dimmer light fades it toward SILHOUETTE_MIN_ALPHA.
const SILHOUETTE_FULL_LIGHT := 0.35
const SILHOUETTE_MIN_ALPHA := 0.35
## Matches CombatVisibility.LIGHT_THRESHOLD: below it the player cannot see (or target) the specimen.
const SILHOUETTE_LIGHT_THRESHOLD := 0.025
## Cached walkable distance to the bleeding player; recomputed only when either end changes cell or doors change.
var _scent_from_cell := Vector2.INF
var _scent_to_cell := Vector2.INF
var _scent_path_length: float = INF
var sleep_simulating := false
var sleep_interrupted := false
var _logical_position := Vector2.ZERO
var _sleep_minute := 0.0
var _sleep_entrance := Vector2.ZERO
var _sleep_entrance_radius := 0.0
var _sleep_near_entrance := false
var _sleep_blocked_reported := false
var _shelter_door: Area2D

@onready var combat_anatomy: Anatomy = $CombatAnatomy
@onready var combat_target: Target = $CombatTarget
@onready var _silhouette: Polygon2D = $Silhouette
@onready var _normal_material: Material = _silhouette.material
@onready var _debug_label: Label = $DebugStatus
@onready var _contact: Area2D = $Contact


func configure(player: CharacterBody2D, bunker: Node2D, walls: Node2D,
		doors: Array[Node], patrol: Array[Vector2], clock: Callable) -> void:
	_player = player
	_player_health = player.get_node_or_null("Health")
	_player_combat = player.get_node_or_null("CombatController")
	StimulusBus.listen(_on_stimulus)
	combat_anatomy.defeated.connect(_on_combat_defeated)
	_clock = clock
	_memory.half_life_minutes = memory_half_life_minutes
	_memory.visit(global_position)
	_decision_rng.seed = 401
	_silhouette.hide()
	_bunker = bunker
	_walls = walls
	_doors = doors
	_patrol = patrol
	_navigation.rebuild(_bunker, _walls, _doors)
	_set_destination(_patrol[0])


func navigation_changed() -> void:
	_route_dirty = true
	_scent_from_cell = Vector2.INF


## Stimulus bus listener. Sounds, weakened by walls and closed doors on the way, go to `hear_noise`; its own sounds
## are ignored.
func _on_stimulus(type: StringName, origin: Vector2, strength: float, source: Node) -> void:
	if source == self:
		return
	if type == StimulusBus.SOUND:
		var perceived := StimulusBus.perceived_strength(get_world_2d().direct_space_state, origin, global_position,
			strength, [get_rid()])
		if perceived > 0.0:
			hear_noise(origin, perceived)


func hear_noise(origin: Vector2, radius: float) -> void:
	if not is_instance_valid(_player) or _caught or combat_anatomy.is_defeated() or (state == State.CHASE and player_sensed):
		return
	var hearing_limit := minf(radius, hearing_radius * _senses_factor())
	if global_position.distance_to(origin) > hearing_limit:
		return
	var approximate := origin.snapped(NOISE_POSITION_GRID)
	_memory.record("sound", approximate, _memory_minute(), "heard")
	# Blind pursuit: while charging, each sound refreshes the target and keeps the chase alive.
	if state == State.CHASE:
		last_known_position = approximate
		_time_without_sight = 0.0
		if destination.distance_to(approximate) >= ROUTE_REFRESH_DISTANCE:
			_set_destination(approximate)
		return
	var target := _preferred_destination(approximate, 110.0, "sound")
	if state == State.SEARCH:
		# Keep the visual memory separate from the latest audible disturbance.
		state = State.SEARCH
		_remaining = search_duration
		_search_step = 0
		_set_destination(target)
	else:
		state = State.INVESTIGATE
		_remaining = investigation_duration
		_set_destination(target)


func _physics_process(delta: float) -> void:
	if sleep_simulating or not is_instance_valid(_player) or _caught or combat_anatomy.is_defeated():
		return
	_update_silhouette()
	if _strike_recovery > 0.0:
		_strike_recovery = maxf(0.0, _strike_recovery - delta)
		velocity = Vector2.ZERO
		return
	if _contact.overlaps_body(_player):
		_try_strike(_player)
		if _caught or _strike_recovery > 0.0:
			return
	_refresh_route_if_needed()

	_detection_in -= delta
	if _detection_in <= 0.0:
		_detection_in = detection_interval
		_observe_player()

	_update_behavior_timers(delta)

	_follow_route(delta)
	_emit_footsteps(delta)
	_memory.visit(global_position)
	if _arrived():
		_update_at_destination(delta)

	if _debug:
		var detection := "Smelled" if player_sensed else ("Remembered" if has_last_known else "Unknown")
		_debug_label.text = "%s · %s" % [State.keys()[state].capitalize(), detection]
		queue_redraw()


func _refresh_route_if_needed() -> void:
	if not _route_dirty:
		return
	_navigation.rebuild(_bunker, _walls, _doors)
	_route_dirty = false
	_route_outcome_recorded = false
	if state == State.RETURN_TO_PATROL:
		_return_to_patrol()
	else:
		_repath()


func _update_behavior_timers(delta: float) -> void:
	_remaining -= delta
	if state == State.CHASE and not player_sensed:
		_time_without_sight += delta
		if _time_without_sight >= target_memory_duration:
			_begin_search()
	if state == State.INVESTIGATE or state == State.SEARCH:
		if _remaining <= 0.0:
			if state == State.INVESTIGATE and not _route_outcome_recorded:
				_memory.record("investigation", logical_position(), _memory_minute(), "timed out")
			_return_to_patrol()



func _observe_player() -> void:
	var was_sensed := player_sensed
	var offset := _player.global_position - logical_position()
	player_sensed = _smells_player()
	if not player_sensed:
		return
	last_known_position = _player.global_position
	var sector := last_known_position.snapped(Memory.LOCATION_SIZE)
	if not was_sensed or sector != _last_sighting_sector:
		# Kept as "sighting" in memory: a direct, exact contact with the prey.
		_memory.record("sighting", last_known_position, _memory_minute(), "smelled")
		_last_sighting_sector = sector
	if not was_sensed and state in [State.INVESTIGATE, State.SEARCH] and _next >= 2:
		_memory.record("success", logical_position(), _memory_minute(), "reacquired prey")
	has_last_known = true
	_time_without_sight = 0.0
	facing = offset.normalized()
	if state != State.CHASE or destination.distance_to(last_known_position) >= ROUTE_REFRESH_DISTANCE:
		state = State.CHASE
		_decision = "scent of prey"
		_set_destination(last_known_position)


## Close range through open space, or a long walkable distance while the player bleeds.
func _smells_player() -> bool:
	var from := logical_position()
	var to := _player.global_position
	var factor := _senses_factor()
	var distance := from.distance_to(to)
	if distance <= smell_radius * factor and _line_clear(to, CONTACT_BLOCKERS):
		return true
	if _player_health == null or not _player_health.is_bleeding() or distance > bleed_smell_radius * factor:
		return false
	return _scent_path_length_to(from, to) <= bleed_smell_radius * factor


## Walkable distance between two points (INF when unreachable), cached per NOISE_POSITION_GRID cell pair.
func _scent_path_length_to(from: Vector2, to: Vector2) -> float:
	var from_cell := (from / NOISE_POSITION_GRID).floor()
	var to_cell := (to / NOISE_POSITION_GRID).floor()
	if from_cell == _scent_from_cell and to_cell == _scent_to_cell:
		return _scent_path_length
	_scent_from_cell = from_cell
	_scent_to_cell = to_cell
	_scent_path_length = INF
	var path := _navigation.path_between(from, to, Callable())
	if path.is_empty() or path[-1].distance_to(to) > 30.0:
		return INF
	var length := from.distance_to(path[0])
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	_scent_path_length = length
	return length


## The sensory organs region dulls smell and hearing while impaired.
func _senses_factor() -> float:
	return 1.0 - combat_anatomy.impairment(&"senses", _memory_minute())


func _emit_footsteps(delta: float) -> void:
	if velocity.length_squared() < 100.0:
		return
	_until_step -= delta
	if _until_step > 0.0:
		return
	var charging := state == State.CHASE
	_until_step = chase_step_interval if charging else step_interval
	footstep.emit(global_position, chase_step_noise_radius if charging else step_noise_radius)


func can_interrupt_rest() -> bool:
	return player_sensed and not _route.is_empty() \
		and _route[-1].distance_to(_player.global_position) <= ROUTE_REFRESH_DISTANCE + 9.0


func _line_clear(point: Vector2, mask := SIGHT_BLOCKERS) -> bool:
	var query := PhysicsRayQueryParameters2D.create(logical_position(), point, mask)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _begin_search() -> void:
	state = State.SEARCH
	_remaining = search_duration
	_search_step = 0
	_set_destination(last_known_position)


func _return_to_patrol() -> void:
	state = State.RETURN_TO_PATROL
	has_last_known = false
	_patrol_pause = 0.0
	var shortest := INF
	var best := _patrol_index
	for i in range(_patrol.size()):
		var path := _navigation.path_between(logical_position(), _patrol[i], _can_enter_cell)
		if not path.is_empty() and path[-1].distance_to(_patrol[i]) <= ROUTE_REFRESH_DISTANCE \
				and float(path.size()) < shortest:
			shortest = path.size()
			best = i
	_patrol_index = best
	_set_destination(_patrol[_patrol_index])


func _update_at_destination(delta: float) -> void:
	if _record_route_outcome():
		return
	match state:
		State.PATROL:
			_patrol_pause += delta
			facing = facing.rotated(delta * 1.7)
			if _patrol_pause >= 0.65:
				_patrol_pause = 0.0
				_patrol_index = (_patrol_index + 1) % _patrol.size()
				_set_destination(_preferred_destination(_patrol[_patrol_index], 190.0, "patrol schedule"))
		State.INVESTIGATE:
			facing = facing.rotated(delta * 2.0)
		State.SEARCH:
			if _search_step == 0:
				_search_anchor = logical_position()
			if _search_step < SEARCH_OFFSETS.size():
				var probe: Vector2 = _search_anchor + SEARCH_OFFSETS[_search_step]
				_set_destination(_preferred_destination(probe, 95.0, "local search"))
				_search_step += 1
			else:
				facing = facing.rotated(delta * 2.0)
		State.RETURN_TO_PATROL:
			if logical_position().distance_to(destination) <= ROUTE_REFRESH_DISTANCE:
				state = State.PATROL
			else:
				# A sealed room can temporarily isolate the specimen from its territory.
				facing = facing.rotated(delta * 1.7)
		State.CHASE:
			if not sleep_simulating and player_sensed and not _route.is_empty() \
					and global_position.distance_to(last_known_position) <= FINAL_APPROACH_DISTANCE \
					and _line_clear(last_known_position, CONTACT_BLOCKERS):
				# Finish within the local clearance of a completed route.
				_move_toward(last_known_position, _effective_speed(), delta)


func _memory_minute() -> float:
	return _sleep_minute if sleep_simulating else float(_clock.call())


func _score_destination(point: Vector2, now: float) -> float:
	return _memory.location_interest(point, now) * 0.55 + _memory.route_preference(point, now, _doors)


func _preferred_destination(base: Vector2, radius: float, reason: String) -> Vector2:
	_decision = reason
	var now := _memory_minute()
	var start := logical_position()
	var baseline := _score_destination(base, now) + 0.8
	var candidates: Dictionary = {}
	for entry in _memory.records.values():
		if not (entry.kind == "success" or (entry.kind in ["sound", "sighting"] and entry.count >= 2)):
			continue
		var known: Variant = _memory.explored_point(entry.location)
		if known == null:
			continue
		var point: Vector2 = known
		if candidates.has(point) or point.distance_to(base) > radius \
				or point.distance_to(start) < 36.0 or point.distance_to(start) > 345.0:
			continue
		var strength := _score_destination(point, now) + _decision_rng.randf_range(-0.14, 0.14)
		if strength > baseline:
			candidates[point] = strength
	var ranked := candidates.keys()
	ranked.sort_custom(func(a: Vector2, b: Vector2) -> bool: return candidates[a] > candidates[b])
	for i in range(mini(ranked.size(), 4)):
		var point: Vector2 = ranked[i]
		var path := _navigation.path_between(start, point, _can_enter_cell)
		if not path.is_empty() and path[-1].distance_to(point) <= ROUTE_REFRESH_DISTANCE \
				and _memory.knows_path(path):
			_decision = "learned approach"
			return point
	return base


func _record_route_outcome() -> bool:
	if _route_outcome_recorded or state not in [State.INVESTIGATE, State.CHASE, State.SEARCH]:
		return false
	_route_outcome_recorded = true
	var point := logical_position()
	var now := _memory_minute()
	var distance := point.distance_to(destination)
	if not _route.is_empty() and distance <= ROUTE_REFRESH_DISTANCE:
		if state == State.INVESTIGATE:
			_memory.record("investigation", point, now, "reached without contact")
		if point.distance_to(_route_start) > 22.0:
			_memory.record("success", point, now, "reached target")
	elif distance > ROUTE_REFRESH_DISTANCE:
		var probe_end := point + (destination - point).limit_length(70.0)
		var query := PhysicsRayQueryParameters2D.create(point, probe_end, CONTACT_BLOCKERS)
		var obstruction := get_world_2d().direct_space_state.intersect_ray(query)
		for door in _doors:
			if door.is_open or obstruction.get("collider") != door.get_node("Blocker"):
				continue
			var position_at_door: Vector2 = door.global_position
			_memory.record("blocked", position_at_door, now, "closed door", str(door.name))
			_memory.record("investigation", point, now, "blocked")
			if state != State.CHASE:
				var penalty := absf(minf(0.0, _memory.route_preference(position_at_door, now, _doors)))
				_remaining /= 1.0 + penalty * 0.35
				var alternative := _preferred_destination(destination, 180.0, "blocked entrance")
				if alternative != destination:
					_set_destination(alternative)
					return true
			break
	return false


func memory_debug_summary() -> String:
	return _memory.debug_summary(_memory_minute()) + "\nPreferred: " + _decision


func _set_destination(point: Vector2) -> void:
	destination = point
	_route_start = logical_position()
	_route_outcome_recorded = false
	_repath()


func _repath() -> void:
	_route = _navigation.path_between(logical_position(), destination, _can_enter_cell)
	_next = 0
	if not _route.is_empty() and logical_position().distance_to(_route[0]) < 2.0:
		_next = 1


func _can_enter_cell(point: Vector2) -> bool:
	var transform_at_start := global_transform
	transform_at_start.origin = logical_position()
	var displacement := point - transform_at_start.origin
	return displacement.length_squared() < 0.01 or not test_move(transform_at_start, displacement)


func _arrived() -> bool:
	return _next >= _route.size()


func _follow_route(delta: float) -> void:
	velocity = Vector2.ZERO
	while not _arrived() and global_position.distance_to(_route[_next]) <= 2.0:
		_next += 1
	if not _arrived():
		_move_toward(_route[_next], _effective_speed(), delta)


func _move_toward(point: Vector2, speed: float, delta: float) -> void:
	var offset := point - global_position
	if not player_sensed and offset.length_squared() > 4.0:
		facing = offset.normalized()
	velocity = offset.limit_length(speed * delta) / delta
	move_and_slide()


func logical_position() -> Vector2:
	return _logical_position if sleep_simulating else global_position


func begin_sleep_simulation(entrance: Vector2, radius: float, door: Area2D) -> void:
	if combat_anatomy.is_defeated():
		return
	_logical_position = global_position
	sleep_simulating = true
	sleep_interrupted = false
	_sleep_entrance = entrance
	_sleep_entrance_radius = radius + ($Collision.shape as CircleShape2D).radius
	_shelter_door = door
	_sleep_near_entrance = _logical_position.distance_to(entrance) <= _sleep_entrance_radius
	_sleep_blocked_reported = false
	velocity = Vector2.ZERO
	_silhouette.hide()


func advance_sleep(minutes: float, start_minute: float) -> float:
	if combat_anatomy.is_defeated():
		return minutes
	var used := 0.0
	while used < minutes and not sleep_interrupted:
		_sleep_minute = start_minute + used
		_refresh_route_if_needed()
		_observe_player()
		if can_interrupt_rest():
			sleep_interrupted = true
			break
		var slice := minf(SLEEP_SLICE, minutes - used)
		_update_behavior_timers(slice)
		_advance_logical_route(slice)
		used += slice
	if _debug:
		queue_redraw()
	return used


func _advance_logical_route(seconds: float) -> void:
	var speed := _effective_speed()
	var distance := seconds * speed
	while distance > 0.001 and not _arrived():
		var target := _route[_next]
		var motion := (target - _logical_position).limit_length(distance)
		var transform_at_start := global_transform
		transform_at_start.origin = _logical_position
		if test_move(transform_at_start, motion):
			# Keep the last clear logical position and reconsider the path next slice.
			_repath()
			return
		_logical_position += motion
		_memory.visit(_logical_position)
		distance -= motion.length()
		if not player_sensed and motion.length_squared() > 0.01:
			facing = motion.normalized()
		_record_entrance_activity()
		if _logical_position.distance_squared_to(target) < 0.0001:
			_next += 1
		if _observe_sleep_contact():
			return
	if _arrived():
		if _sleep_near_entrance and not _sleep_blocked_reported and not _shelter_door.is_open \
				and destination.distance_to(_shelter_door.global_position) < 55.0 \
				and _logical_position.distance_to(destination) > ROUTE_REFRESH_DISTANCE:
			_sleep_blocked_reported = true
			sleep_activity.emit("blocked", _logical_position, 0.9, _sleep_minute)
		var time_at_destination := distance / maxf(speed, 0.001)
		_update_at_destination(time_at_destination)


func _observe_sleep_contact() -> bool:
	_observe_player()
	sleep_interrupted = can_interrupt_rest()
	return sleep_interrupted


func _record_entrance_activity() -> void:
	var nearby := _logical_position.distance_to(_sleep_entrance) <= _sleep_entrance_radius
	if nearby == _sleep_near_entrance:
		return
	_sleep_near_entrance = nearby
	_sleep_blocked_reported = false
	sleep_activity.emit("approach" if nearby else "retreat", _logical_position,
		0.75 if nearby else 0.57, _sleep_minute)
	if nearby:
		sleep_activity.emit("footsteps", _logical_position, 0.65, _sleep_minute)


func finish_sleep_simulation() -> void:
	if not sleep_simulating:
		return
	global_position = _logical_position
	reset_physics_interpolation()
	velocity = Vector2.ZERO
	sleep_simulating = false
	_detection_in = 0.0
	# Logical movement already advanced the shared route and waypoint index.
	_update_silhouette()


func _on_catch_body_entered(body: Node2D) -> void:
	_try_strike(body)


func _try_strike(body: Node2D) -> void:
	if not sleep_simulating and body == _player and not _caught and _strike_recovery <= 0.0 \
			and not combat_anatomy.is_defeated() and _line_clear(body.global_position, CONTACT_BLOCKERS):
		struck_player.emit()


## Called by the encounter when a strike landed but the player survived.
func begin_strike_recovery() -> void:
	_record_strike_success()
	_strike_recovery = strike_recovery_seconds
	velocity = Vector2.ZERO


## Called by the encounter when a strike killed the player.
func confirm_catch() -> void:
	if _caught:
		return
	_record_strike_success()
	_caught = true
	caught.emit()


func is_recovering_from_strike() -> bool:
	return _strike_recovery > 0.0


func _record_strike_success() -> void:
	if logical_position().distance_to(_route_start) > 22.0:
		_memory.record("success", logical_position(), _memory_minute(), "caught prey")


func _effective_speed() -> float:
	var normal := chase_speed if state == State.CHASE else patrol_speed
	return normal * (1.0 - combat_anatomy.impairment(&"legs", _memory_minute()))


func threatens_player() -> bool:
	if combat_anatomy.is_defeated() or _caught:
		return false
	return player_sensed or state == State.CHASE or (logical_position().distance_to(_player.global_position) <= 110.0
		and _line_clear(_player.global_position, CONTACT_BLOCKERS))


func combat_impairments() -> String:
	return "Defeated" if combat_anatomy.is_defeated() else combat_anatomy.active_summary(_memory_minute())


func _on_combat_defeated() -> void:
	velocity = Vector2.ZERO
	player_sensed = false
	hide()
	set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)


## Draws the silhouette when the player has a clear line to the specimen and it stands in light (lamps or the
## flashlight), using the same light rule as targeting, so what you see is what you can shoot. Dim light fades it.
## It has no bearing on the specimen's own senses.
func _update_silhouette() -> void:
	if sleep_simulating:
		_silhouette.visible = false
		return
	_silhouette_has_sight = _line_clear(_player.global_position)
	var light := 1.0
	if not _reveal_override and _player_combat != null and _player_combat.has_method("light_level_at"):
		light = _player_combat.light_level_at(global_position)
	_silhouette.visible = _reveal_override or (_silhouette_has_sight and light >= SILHOUETTE_LIGHT_THRESHOLD)
	_silhouette.modulate.a = 1.0 if _reveal_override else lerpf(SILHOUETTE_MIN_ALPHA, 1.0,
		clampf(light / SILHOUETTE_FULL_LIGHT, 0.0, 1.0))


func set_reveal_override(enabled: bool) -> void:
	if enabled and _unshaded_material == null:
		_unshaded_material = CanvasItemMaterial.new()
		_unshaded_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_reveal_override = enabled
	combat_target.reveal_override = enabled
	_silhouette.material = _unshaded_material if enabled else _normal_material
	if is_instance_valid(_player):
		_update_silhouette()
	else:
		_silhouette.visible = not sleep_simulating and enabled


func set_debug_enabled(enabled: bool) -> void:
	_debug = enabled
	_debug_label.visible = enabled
	queue_redraw()


func _draw() -> void:
	if not _debug:
		return
	draw_circle(Vector2.ZERO, smell_radius * _senses_factor(), Color(1, 0.42, 0.18, 0.13))
	draw_circle(Vector2.ZERO, hearing_radius * _senses_factor(), Color(0.45, 0.9, 1.0, 0.35), false, 1.0)
	var origin := to_local(logical_position())
	if sleep_simulating:
		draw_circle(origin, 6.0, Color(0.45, 0.9, 1.0), false, 2.0)
	for i in range(_next, _route.size()):
		var point := to_local(_route[i])
		draw_line(origin, point, Color(0.45, 0.9, 1.0), 2.0)
		origin = point
	draw_circle(to_local(destination), 5.0, Color(0.45, 0.9, 1.0), false, 2.0)
	if has_last_known:
		draw_circle(to_local(last_known_position), 9.0, Color(1.0, 0.4, 0.25), false, 2.0)
