extends SceneTree
## Lunger acceptance tests in its test room (scenes/test_rooms/lunger_test_room.tscn), Milestone 1 of the enemy task.
## Counts and timings come from lunger_stats.tres, so tuning does not break the tests.
## - a walking player who sidesteps at a right angle after each tell (0.25 s reaction) avoids every dash of a full
##   combo (unless a dash is baited into a wall first, which also ends it);
## - every tell lasts at least 0.45 s: the windup and each re-aim pause;
## - a player who stands still takes exactly one 25-damage hit per combo; the hit ends the combo (no further dash)
##   and starts a 3 s recovery;
## - a dash into a pillar stuns it for `stun_seconds`; recovery takes 1.5x damage;
## - it is drawn whenever the player has a clear line to it (even in shadow), and hidden behind a pillar;
## - two dashes break the barricade, the welded door holds;
## - dash noise reaches the stimulus bus (12 tiles) and wakes the Specimen;
## - it walks home when leashed, and never ends up inside a wall.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_lunger.gd

const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")
const WorldUnits = preload("res://scripts/core/world_units.gd")
const REACTION_SECONDS := 0.25
const SOLID := 1 | 16

var _room: Node
var _player: CharacterBody2D
var _lunger: CharacterBody2D
var _specimen: CharacterBody2D
var _failures: int = 0
var _stimuli: Array[Dictionary] = []
var _hits: int = 0
## Dash number (1-based) of the first hit in the current combo, 0 when nothing hit.
var _first_hit_dash: int = 0
var _dashes: int = 0
var _clipped: int = 0
var _full_combos_dodged: int = 0
var _shortest_reaim: float = INF


func _initialize() -> void:
	_room = (load("res://scenes/test_rooms/lunger_test_room.tscn") as PackedScene).instantiate()
	root.add_child(_room)
	current_scene = _room
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _ticks(seconds: float) -> int:
	return roundi(seconds * Engine.physics_ticks_per_second)


func _place(body: CharacterBody2D, point: Vector2) -> void:
	body.global_position = point
	body.velocity = Vector2.ZERO
	body.reset_physics_interpolation()


func _heal() -> void:
	_player.health.health = _player.health.maximum_health
	_player.health._invulnerable_for = 0.0
	_player.health.stop_bleeding()


func _reset_lunger(at: Vector2) -> void:
	_lunger.machine.transition_to(&"Idle")
	_lunger.has_last_known = false
	_lunger.consume_heard()
	_place(_lunger, at)


func _on_stimulus(type: StringName, at: Vector2, strength: float, source: Node) -> void:
	_stimuli.append({"type": type, "at": at, "strength": strength, "source": source})


func _watch_clipping() -> void:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _lunger.global_position
	query.collision_mask = SOLID
	query.exclude = [_lunger.get_rid()]
	if not _lunger.get_world_2d().direct_space_state.intersect_point(query).is_empty():
		_clipped += 1


func _run() -> void:
	_player = _room.get_node("Player")
	_lunger = _room.get_node("Lunger")
	_specimen = _room.get_node("Specimen01")
	await physics_frame
	await physics_frame
	_player.set_controls_locked(true)
	_player.health.set_god_mode(false)
	StimulusBus.listen(_on_stimulus)
	_lunger.struck_player.connect(func(_d: float, _k: Vector2) -> void:
		_hits += 1
		if _first_hit_dash == 0:
			_first_hit_dash = _dashes)
	_lunger.state_changed.connect(func(s: StringName) -> void: _dashes += 1 if s == &"Dash" else 0)
	_check(is_equal_approx(_lunger.walk_speed(), 190.0 * 0.4), "walks at 0.4x player walk (%.1f)" % _lunger.walk_speed())

	for distance: float in [60.0, 100.0, 140.0]:
		await _dodge_combo(distance)
	if _lunger.stats.reaim_seconds > 0.0:
		_check(_full_combos_dodged >= 1, "at least one full %d-dash combo was dodged (%d)" % [_lunger.stats.dashes_per_combo, _full_combos_dodged])
	if _lunger.stats.dashes_per_combo > 1 and _lunger.stats.reaim_seconds > 0.0:
		_check(_shortest_reaim >= _lunger.stats.reaim_seconds - 0.001, "every re-aim pause lasts %.2f s (shortest %.2f s)" % [_lunger.stats.reaim_seconds, _shortest_reaim])
	await _stand_still_combo()
	await _visibility()
	await _pillar_stun()
	_recovery_multiplier()
	await _barricade_and_welded_door()
	await _leash()
	_check(_clipped == 0, "never inside a wall or door (%d ticks)" % _clipped)
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)


## The player waits at each tell, reacts after REACTION_SECONDS, then walks at a right angle to the Lunger.
func _dodge_combo(distance: float) -> void:
	_heal()
	_hits = 0
	_first_hit_dash = 0
	_dashes = 0
	_stimuli.clear()
	_reset_lunger(Vector2(384, 300))
	_place(_player, Vector2(384 - distance, 300))
	var tell_time := 0.0
	var dodge := Vector2.ZERO
	var stunned := false
	var last_state := &""
	var reaim_time := 0.0
	for tick in _ticks(8.0):
		await physics_frame
		_watch_clipping()
		var state: StringName = _lunger.state_name()
		if state != last_state:
			if last_state == &"Reaim":
				_shortest_reaim = minf(_shortest_reaim, reaim_time)
			reaim_time = 0.0
			if state == &"Windup" or state == &"Reaim":
				tell_time = 0.0
				dodge = Vector2.ZERO
			last_state = state
		if state in [&"Recovery", &"Stunned", &"Cooldown"]:
			stunned = state == &"Stunned"
			break
		tell_time += 1.0 / Engine.physics_ticks_per_second
		if state == &"Reaim":
			reaim_time += 1.0 / Engine.physics_ticks_per_second
		if state in [&"Windup", &"Reaim", &"Dash"] and tell_time >= REACTION_SECONDS:
			# A player picks one sidestep direction per tell (the side with more open floor) and holds it.
			if dodge == Vector2.ZERO:
				dodge = (_player.global_position - _lunger.global_position).normalized().orthogonal()
				if _open_floor(_player.global_position, -dodge) > _open_floor(_player.global_position, dodge):
					dodge = -dodge
			_player.velocity = dodge * 190.0
			_player.move_and_slide()
	if _lunger.stats.reaim_seconds > 0.0:
		_check(_hits == 0, "sidestepping after each tell avoids every dash (start %d px, %d hit)" % [distance, _hits])
	else:
		# Double dash with no pause: the windup is the only tell. A sidestep clears the first dash; the chained
		# dash re-aims at the player and may land, but a combo still hits at most once.
		_check(_first_hit_dash != 1, "sidestepping after the windup avoids the first dash (start %d px, hit on dash %d)" % [distance, _first_hit_dash])
		_check(_hits <= 1, "the combo lands at most one hit (start %d px, %d hits)" % [distance, _hits])
	# A dodge that drifts the player near a wall can bait a dash into it: that stun also ends the combo.
	var full: int = _lunger.stats.dashes_per_combo
	_check(_dashes == full or stunned, "combo ran to %d dashes or a wall stun (start %d px, %d dashes)" % [full, distance, _dashes])
	if _dashes == full and _hits == 0:
		_full_combos_dodged += 1
	var loud := _stimuli.filter(func(s: Dictionary) -> bool:
		return s.source == _lunger and s.type == StimulusBus.SOUND)
	_check(loud.size() >= _dashes, "each dash emits a sound stimulus (%d for %d dashes)" % [loud.size(), _dashes])
	if not loud.is_empty():
		_check(is_equal_approx(float(loud[0].strength), WorldUnits.tiles(12.0)), "dash noise is 12 tiles (%.0f px)" % float(loud[0].strength))


func _open_floor(from: Vector2, direction: Vector2) -> float:
	var query := PhysicsRayQueryParameters2D.create(from, from + direction * 400.0, SOLID)
	var hit := _player.get_world_2d().direct_space_state.intersect_ray(query)
	return 400.0 if hit.is_empty() else from.distance_to(hit.position)


func _stand_still_combo() -> void:
	_heal()
	_hits = 0
	_reset_lunger(Vector2(380, 60))
	_place(_player, Vector2(380, 160))
	var tell_seconds := 0.0
	var saw_windup := false
	var dashes_after_hit := 0
	var state_after_hit := &""
	var recovery_seconds := 0.0
	var tick_seconds := 1.0 / Engine.physics_ticks_per_second
	var last := &""
	for tick in _ticks(14.0):
		await physics_frame
		_watch_clipping()
		_player.velocity = Vector2.ZERO
		var state: StringName = _lunger.state_name()
		if state == &"Windup":
			saw_windup = true
			tell_seconds += tick_seconds
		if _hits > 0:
			if state_after_hit == &"":
				state_after_hit = state
			if state == &"Dash" and last != &"Dash":
				dashes_after_hit += 1
			if state == &"Recovery":
				recovery_seconds += tick_seconds
		last = state
		if state == &"Alert" and _hits > 0:
			break
	_check(saw_windup and tell_seconds >= 0.45, "windup tell lasts at least 0.45 s (%.2f s)" % tell_seconds)
	_check(_hits == 1, "a standing player is hit once per combo (%d hits)" % _hits)
	_check(state_after_hit == &"Recovery" and dashes_after_hit == 0, "a hit ends the combo (next %s, %d more dashes)" % [state_after_hit, dashes_after_hit])
	_check(absf(recovery_seconds - _lunger.stats.recovery_seconds) < 0.05, "recovery lasts %.1f s (%.2f s)" % [_lunger.stats.recovery_seconds, recovery_seconds])
	_check(is_equal_approx(_player.health.health, 75.0), "one combo deals at most 25 damage (health %.0f)" % _player.health.health)
	_heal()
	_player.health.set_god_mode(true)
	_check(not _player.health.take_damage(25.0, Vector2(100, 0)) and is_equal_approx(_player.health.health, 100.0),
		"god mode takes no health")
	_player.health.set_god_mode(false)


## Drawn whenever the player has a clear line to it, so shadows never hide it; hidden behind a pillar.
func _visibility() -> void:
	_reset_lunger(Vector2(380, 300))
	_place(_player, Vector2(160, 300))
	await physics_frame
	await physics_frame
	_check(_lunger.body_visual.visible, "drawn when the player has a clear line to it")
	_reset_lunger(Vector2(256, 120))
	_place(_player, Vector2(256, 300))
	await physics_frame
	await physics_frame
	_check(not _lunger.body_visual.visible, "hidden when a pillar is between it and the player")


func _pillar_stun() -> void:
	_reset_lunger(Vector2(380, 192))
	_place(_player, Vector2(110, 470))
	_lunger.aim_direction = Vector2.LEFT
	_lunger.machine.transition_to(&"Dash", {"index": 1})
	var stun_ticks := 0
	var stunned := false
	for tick in _ticks(4.0):
		await physics_frame
		_watch_clipping()
		if _lunger.state_name() == &"Stunned":
			stunned = true
			stun_ticks += 1
		elif stunned:
			break
	_check(stunned, "a dash into a pillar stuns it")
	_check(absf(stun_ticks / float(Engine.physics_ticks_per_second) - _lunger.stats.stun_seconds) < 0.05,
		"pillar stun lasts %.2f s (%.2f s)" % [_lunger.stats.stun_seconds, stun_ticks / float(Engine.physics_ticks_per_second)])
	_check(_lunger.global_position.x > 280.0, "it stopped at the pillar, not inside it (x %.0f)" % _lunger.global_position.x)


func _recovery_multiplier() -> void:
	var anatomy: Node = _lunger.anatomy
	var sac: Resource = anatomy.regions[0]
	_lunger.machine.transition_to(&"Recovery")
	var before: float = anatomy.health
	anatomy.apply_hit(sac, _lunger.minute())
	_check(is_equal_approx(before - anatomy.health, 27.0 * 1.5), "recovery takes 1.5x damage (%.1f)" % (before - anatomy.health))
	_lunger.machine.transition_to(&"Idle")
	before = anatomy.health
	anatomy.apply_hit(sac, _lunger.minute())
	_check(is_equal_approx(before - anatomy.health, 27.0), "normal damage outside recovery (%.1f)" % (before - anatomy.health))
	anatomy.health = anatomy.maximum_health


func _dash_from(at: Vector2, direction: Vector2) -> StringName:
	_reset_lunger(at)
	_lunger.aim_direction = direction
	_lunger.machine.transition_to(&"Dash", {"index": 1})
	for tick in _ticks(1.0):
		await physics_frame
		_watch_clipping()
		if _lunger.state_name() != &"Dash":
			break
	return _lunger.state_name()


func _barricade_and_welded_door() -> void:
	_place(_player, Vector2(110, 470))
	var barricade: Node = _room.get_node("Bunker/Barricade")
	var first := await _dash_from(Vector2(642, 80), Vector2.UP)
	_check(first == &"Stunned" and barricade.hits_left == 1, "first dash damages the barricade (%s, %d left)" % [first, barricade.hits_left])
	await _dash_from(Vector2(642, 80), Vector2.UP)
	_check(barricade.hits_left == 0 and not barricade.is_blocking(), "second dash breaks the barricade")
	await physics_frame
	await physics_frame
	var path: PackedVector2Array = _lunger._navigation.path_between(Vector2(642, 80), Vector2(642, -100), Callable())
	_check(not path.is_empty() and path[-1].distance_to(Vector2(642, -100)) < 30.0, "broken barricade opens the closet route")
	var door: Node = _room.get_node("Bunker/WeldedDoor")
	var result := await _dash_from(Vector2(342, 430), Vector2.DOWN)
	_check(result == &"Stunned", "a dash into the welded door stuns it (%s)" % result)
	_check(_specimen.state != _specimen.State.PATROL,
		"dash noise reaches the Specimen behind the welded door (state %s)" % _specimen.State.keys()[_specimen.state])
	_check(not door.is_open and door.welded, "the welded door holds")
	door.interact()
	_check(not door.is_open, "the welded door cannot be opened")


func _leash() -> void:
	# Out of sight in a corner of the closet, so the Lunger has nobody to chase on its way home.
	_place(_player, Vector2(612, -146))
	_reset_lunger(Vector2(50, 400))
	_lunger.investigate(Vector2(30, 400))
	_lunger.machine.transition_to(&"Alert")
	var returned_home := false
	var left_alert := false
	for tick in _ticks(14.0):
		await physics_frame
		_watch_clipping()
		if _lunger.state_name() == &"Return":
			left_alert = true
		if left_alert and _lunger.state_name() == &"Idle":
			returned_home = true
			break
	_check(left_alert, "past its leash it turns back")
	_check(returned_home and _lunger.global_position.distance_to(_lunger.home) < 12.0,
		"it walks back home (%.0f px away)" % _lunger.global_position.distance_to(_lunger.home))
