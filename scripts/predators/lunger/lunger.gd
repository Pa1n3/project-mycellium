extends CharacterBody2D
## The Lunger: a heavy, swollen host that shuffles slowly, then explodes into a combo of straight-line dashes.
## Behaviour lives in the child StateMachine (one State script per state under scripts/predators/lunger/states);
## this script owns perception, movement, the dash physics, presentation and debug drawing that the states call.
## It perceives the player only by sight (clear line within `sight_tiles`) and by loud sounds on the stimulus bus.

const Stats = preload("res://scripts/predators/lunger/lunger_stats.gd")
const Navigation = preload("res://scripts/predators/bunker_navigation.gd")
const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")
const WorldUnits = preload("res://scripts/core/world_units.gd")
const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")
const Target = preload("res://scripts/combat/combat_target.gd")
const StateMachine = preload("res://scripts/core/state_machine/state_machine.gd")

## A dash connected with the player. The owner applies it (player Health.take_damage).
signal struck_player(damage: float, knockback: Vector2)
signal state_changed(state_name: StringName)
## A dash ended on an obstacle: kind is &"wall" or &"barricade".
signal dash_impact(kind: StringName, at: Vector2)

## Opaque geometry for sight (walls, closed doors). Glass (16) does not block sight.
const SIGHT_MASK := 1
## What a dash collides with: walls, closed doors, barricades (layer 1), glass (16) and the player (2).
const DASH_MASK := 1 | 2 | 16
const OBSTACLE_MASK := 1 | 16
const ROUTE_REFRESH_SECONDS := 0.4

@export var stats: Stats = preload("res://resources/predators/lunger_stats.tres")

var home := Vector2.ZERO
var last_known := Vector2.ZERO
var has_last_known := false
var heard_position := Vector2.ZERO
var aim_direction := Vector2.RIGHT
var planned_dash_end := Vector2.ZERO
var debug_enabled := false

var _player: CharacterBody2D
var _player_combat: Node
var _player_walk_speed: float = 190.0
var _clock: Callable
var _bunker: Node2D
var _walls: Node2D
var _doors: Array[Node] = []
var _navigation := Navigation.new()
var _route := PackedVector2Array()
var _route_index: int = 0
var _route_goal := Vector2.INF
var _route_age: float = 0.0
var _heard: bool = false
var _dash_left: float = 0.0
var _dash_speed: float = 0.0
var _dashes_this_combo: int = 0

@onready var machine: StateMachine = $StateMachine
@onready var anatomy: Anatomy = $CombatAnatomy
@onready var combat_target: Target = $CombatTarget
@onready var body_visual: Node2D = $Body
@onready var glow: Polygon2D = $Glow
@onready var _shape: CollisionShape2D = $Collision
@onready var _debug_label: Label = $DebugStatus


func configure(player: CharacterBody2D, bunker: Node2D, walls: Node2D, doors: Array[Node], clock: Callable) -> void:
	_player = player
	_player_combat = player.get_node_or_null("CombatController")
	var walk: Variant = player.get("movement_speed")
	_player_walk_speed = float(walk) if walk != null else 190.0
	_clock = clock
	_bunker = bunker
	_walls = walls
	_doors = doors
	home = global_position
	_navigation.rebuild(bunker, walls, doors)
	StimulusBus.listen(_on_stimulus)
	anatomy.defeated.connect(_on_defeated)
	machine.state_changed.connect(_on_state_changed)
	glow.hide()
	machine.start(self)


func state_name() -> StringName:
	return machine.current_name()


## Doors or barricades changed: routes must be rebuilt.
func navigation_changed() -> void:
	_navigation.rebuild(_bunker, _walls, _doors)
	_route_goal = Vector2.INF


## Game clock in minutes (combat impairments are timed on it).
func minute() -> float:
	return float(_clock.call()) if _clock.is_valid() else Time.get_ticks_msec() / 60000.0


# --- Perception -------------------------------------------------------------------------------------------------

func sees_player() -> bool:
	if not is_instance_valid(_player):
		return false
	var reach := WorldUnits.tiles(stats.sight_tiles) * (1.0 - anatomy.impairment(&"senses", minute()))
	if global_position.distance_to(_player.global_position) > reach:
		return false
	return _clear_line(global_position, _player.global_position, SIGHT_MASK)


## Only valid right after `sees_player()` returned true.
func remember_player() -> void:
	last_known = _player.global_position
	has_last_known = true


func investigate(point: Vector2) -> void:
	last_known = point
	has_last_known = true


## True once per loud sound heard since the last call; the position is in `heard_position`.
func consume_heard() -> bool:
	var heard := _heard
	_heard = false
	return heard


func in_engage_range() -> bool:
	return global_position.distance_to(_player.global_position) <= WorldUnits.tiles(stats.engage_tiles)


func beyond_leash() -> bool:
	return global_position.distance_to(home) > WorldUnits.tiles(stats.leash_tiles)


func player_within_leash() -> bool:
	return is_instance_valid(_player) and _player.global_position.distance_to(home) <= WorldUnits.tiles(stats.leash_tiles)


func _on_stimulus(type: StringName, origin: Vector2, strength: float, source: Node) -> void:
	if source == self or type != StimulusBus.SOUND or anatomy.is_defeated():
		return
	# Walls and closed doors weaken the sound before the loudness and range checks.
	strength = StimulusBus.perceived_strength(get_world_2d().direct_space_state, origin, global_position, strength,
		[get_rid()])
	if strength < WorldUnits.tiles(stats.loud_sound_min_tiles):
		return
	if global_position.distance_to(origin) > minf(strength, WorldUnits.tiles(stats.hearing_tiles)):
		return
	_heard = true
	heard_position = origin


# --- Movement ---------------------------------------------------------------------------------------------------

func walk_speed() -> float:
	return _player_walk_speed * stats.walk_speed_ratio * (1.0 - 0.5 * anatomy.impairment(&"legs", minute()))


func stop() -> void:
	velocity = Vector2.ZERO


## Walks along a navigation route toward `goal`. Returns true once within `stop_distance`.
func walk_toward(goal: Vector2, delta: float, stop_distance: float = 8.0) -> bool:
	if global_position.distance_to(goal) <= stop_distance:
		stop()
		return true
	_route_age += delta
	if _route.is_empty() or _route_age >= ROUTE_REFRESH_SECONDS or _route_goal.distance_to(goal) > 16.0:
		_route = _navigation.path_between(global_position, goal, Callable())
		_route_index = 0
		_route_goal = goal
		_route_age = 0.0
	while _route_index < _route.size() and global_position.distance_to(_route[_route_index]) < 6.0:
		_route_index += 1
	var next := goal if _route_index >= _route.size() else _route[_route_index]
	var offset := next - global_position
	if offset.length_squared() < 0.01:
		stop()
		return false
	velocity = offset.normalized() * minf(walk_speed(), offset.length() / delta)
	face(offset)
	move_and_slide()
	return false


func face(direction: Vector2) -> void:
	if direction.length_squared() > 0.0001:
		body_visual.rotation = direction.angle()


# --- Dash -------------------------------------------------------------------------------------------------------

func dash_length() -> float:
	var crippled := anatomy.impairment(&"legs", minute()) > 0.0
	return WorldUnits.tiles(stats.crippled_dash_tiles if crippled else stats.dash_tiles)


## Points the next dash at the player's current position if seen, otherwise at the last known position.
func track_aim() -> void:
	var target := last_known
	if sees_player():
		remember_player()
		target = _player.global_position
	var offset := target - global_position
	if offset.length_squared() > 1.0:
		aim_direction = offset.normalized()
	planned_dash_end = global_position + aim_direction * free_distance(aim_direction, dash_length())
	face(aim_direction)


## How far the body can travel along `direction` (up to `length`) before touching a wall, door, glass or barricade.
func free_distance(direction: Vector2, length: float) -> float:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape.shape
	query.transform = _shape.global_transform
	query.motion = direction * length
	query.collision_mask = OBSTACLE_MASK
	query.exclude = [get_rid()]
	var result := get_world_2d().direct_space_state.cast_motion(query)
	return length * (result[0] if result.size() > 0 else 1.0)


func begin_combo() -> void:
	_dashes_this_combo = 0


func begin_dash() -> void:
	_dashes_this_combo += 1
	_dash_left = dash_length()
	_dash_speed = _dash_left / stats.dash_seconds
	emit_loud(global_position)


## Advances the dash one physics step: &"moving", &"done", &"hit_player", &"wall" or &"barricade".
## move_and_collide sweeps the body shape, so a dash never passes through walls, doors or glass.
func step_dash(delta: float) -> StringName:
	var step := minf(_dash_left, _dash_speed * delta)
	var motion := aim_direction * step
	velocity = motion / delta
	var collision := move_and_collide(motion, false, 0.08, true)
	if collision == null:
		_dash_left -= step
		if _dash_left <= 0.001:
			stop()
			return &"done"
		return &"moving"
	stop()
	var collider := collision.get_collider() as Node
	if collider != null and collider.is_in_group("player"):
		return &"hit_player"
	emit_loud(global_position)
	if collider != null and collider.has_method("take_dash_hit"):
		collider.call("take_dash_hit")
		dash_impact.emit(&"barricade", global_position)
		return &"barricade"
	dash_impact.emit(&"wall", global_position)
	return &"wall"


func strike_player() -> void:
	struck_player.emit(stats.dash_damage, aim_direction * stats.dash_knockback)


func emit_loud(at: Vector2) -> void:
	StimulusBus.emit_stimulus(StimulusBus.SOUND, at, WorldUnits.tiles(stats.dash_noise_tiles), self)


# --- Presentation -----------------------------------------------------------------------------------------------

## Windup tell: 0 = resting shape, 1 = fully swollen and glowing.
func set_swell(amount: float) -> void:
	var t := clampf(amount, 0.0, 1.0)
	body_visual.scale = Vector2.ONE * lerpf(1.0, 1.35, t)
	glow.visible = t > 0.0
	# The glow must stay larger than the swelling body (radius 19 x 1.35) to read as a halo.
	glow.scale = Vector2.ONE * lerpf(1.3, 2.1, t) * (1.0 + 0.06 * sin(t * 40.0))
	glow.modulate.a = lerpf(0.45, 1.0, t)


## Re-aim tell: a jerky twitch toward the locked direction.
func twitch(progress: float) -> void:
	var jitter := sin(progress * 70.0) * 0.18 * (1.0 - progress)
	body_visual.rotation = aim_direction.angle() + jitter
	glow.visible = true
	glow.scale = Vector2.ONE * (1.5 + 0.2 * sin(progress * 40.0))
	glow.modulate.a = 0.85


## Cooldown tell: 1 = just spent (dim, slow pulse), 0 = normal colour. Uses the colour channels only; the
## presentation pass owns alpha.
func set_tired(amount: float) -> void:
	var t := clampf(amount, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	var shade := lerpf(1.0, lerpf(0.45, 0.65, pulse), t)
	body_visual.modulate = Color(shade, shade, shade * 1.1, body_visual.modulate.a)


func set_slumped(on: bool) -> void:
	body_visual.scale = Vector2(1.15, 0.8) if on else Vector2.ONE
	if on:
		glow.hide()


func set_debug_enabled(enabled: bool) -> void:
	debug_enabled = enabled
	_debug_label.visible = enabled
	queue_redraw()


func _physics_process(_delta: float) -> void:
	_update_presentation()
	if debug_enabled:
		_debug_label.text = "LUNGER %s\nhome %.1f t%s" % [machine.current_name(),
			global_position.distance_to(home) / WorldUnits.TILE, "  ×%.1f dmg" % anatomy.damage_multiplier if anatomy.damage_multiplier > 1.0 else ""]
		queue_redraw()


## Drawn whenever the player has a clear line to it, so a shadow never hides it in plain view. Light only sets how
## strongly it shows: faint (0.35) in darkness, solid at light level 0.35 and above. The windup glow is its own light.
func _update_presentation() -> void:
	if not is_instance_valid(_player) or anatomy.is_defeated():
		return
	var in_sight := _clear_line(_player.global_position, global_position, SIGHT_MASK)
	var light := 1.0
	if _player_combat != null and _player_combat.has_method("light_level_at"):
		light = _player_combat.light_level_at(global_position)
	body_visual.visible = in_sight
	body_visual.modulate.a = lerpf(0.35, 1.0, clampf(light / 0.35, 0.0, 1.0))
	if not in_sight:
		glow.hide()


func _draw() -> void:
	if not debug_enabled:
		return
	var home_local := to_local(home)
	draw_circle(home_local, 4.0, Color(0.4, 0.9, 0.5))
	draw_arc(home_local, WorldUnits.tiles(stats.leash_tiles), 0.0, TAU, 64, Color(0.4, 0.9, 0.5, 0.35), 1.0)
	draw_arc(Vector2.ZERO, WorldUnits.tiles(stats.sight_tiles), 0.0, TAU, 48, Color(1, 0.9, 0.4, 0.25), 1.0)
	if has_last_known:
		var mark := to_local(last_known)
		draw_line(mark + Vector2(-6, -6), mark + Vector2(6, 6), Color(1, 0.4, 0.3), 2.0)
		draw_line(mark + Vector2(-6, 6), mark + Vector2(6, -6), Color(1, 0.4, 0.3), 2.0)
	if machine.current_name() in [&"Windup", &"Reaim", &"Dash"]:
		draw_line(Vector2.ZERO, to_local(planned_dash_end), Color(1, 0.25, 0.2, 0.9), 3.0)
		draw_circle(to_local(planned_dash_end), 5.0, Color(1, 0.25, 0.2, 0.9))


func _clear_line(from: Vector2, to: Vector2, mask: int) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _on_state_changed(next_state: StringName) -> void:
	state_changed.emit(next_state)
	queue_redraw()


func _on_defeated() -> void:
	stop()
	hide()
	_shape.set_deferred("disabled", true)
	set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
