extends SceneTree
## Blind predators: no sight, smell at close range through open space only, long walkable-distance smell while the
## player bleeds, bleeding from hits that healing stops, noise keeping a chase alive, and creature footsteps reaching
## the map only within earshot (muffled by walls), marking the room red.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_blind_senses.gd

var _main: Node
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _second: CharacterBody2D
var _health: Node
var _map: Node
var _door: Node
var _failures: int = 0
var _tick: int = 0
var _phase: String = "setup"
var _phase_start: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _place(body: CharacterBody2D, point: Vector2) -> void:
	body.global_position = point
	body.velocity = Vector2.ZERO
	body.reset_physics_interpolation()


func _start(phase: String) -> void:
	_phase = phase
	_phase_start = _tick


func _elapsed() -> int:
	return _tick - _phase_start


func _sensed_at(player_at: Vector2, specimen_at: Vector2) -> bool:
	_place(_player, player_at)
	_place(_specimen, specimen_at)
	_specimen._observe_player()
	return _specimen.player_sensed


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _phase != "setup" and _phase != "done":
		if _phase != "walking":
			_specimen.begin_strike_recovery()
		_place(_second, Vector2(1010, 1060))
		_second.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"closed":
			if _elapsed() == 3:
				_check(not _sensed_at(Vector2(560, 330), Vector2(760, 330)), "blind: a silent player 200px away in the open is not sensed")
				_check(_sensed_at(Vector2(560, 330), Vector2(630, 330)), "smells a player 70px away in the open")
				_check(not _sensed_at(Vector2(238, 236), Vector2(238, 290)), "closed bulkhead blocks smell")
				_check(not _sensed_at(Vector2(338, 236), Vector2(338, 290)), "glass blocks smell")
				_door.interact()
				_start("open")
		"open":
			if _elapsed() == 3:
				_check(_sensed_at(Vector2(238, 236), Vector2(238, 290)), "open bulkhead lets the scent through")
				_check(not _sensed_at(Vector2(158, 140), Vector2(400, 330)), "not bleeding: no long-range smell")
				_health.take_hit()
				_check(_health.is_bleeding(), "a landed hit starts bleeding")
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				_check(_sensed_at(Vector2(158, 140), Vector2(400, 330)), "bleeding player smelled from far through the open door")
				_door.interact()
				_start("bleed_closed")
		"bleed_closed":
			if _elapsed() == 3:
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				_check(not _sensed_at(Vector2(158, 140), Vector2(400, 330)), "closed door stops even the blood scent")
				_check(_health.heal(10.0), "healing applies while hurt")
				_check(not _health.is_bleeding(), "healing stops bleeding")
				_health.bleeding_remaining = 0.0
				_health._invulnerable_for = 0.0
				_health.bleed_seconds = 0.5
				_health.take_hit()
				_start("bleed_expire")
		"bleed_expire":
			if _elapsed() == 40:
				_check(not _health.is_bleeding(), "bleeding stops on its own after bleed_seconds")
				_chase_by_noise()
				_steps_on_map()
				_start("walk_steps")
		"walk_steps":
			if _elapsed() == 1:
				_specimen._strike_recovery = 0.0
				_place(_specimen, Vector2(700, 330))
				_place(_player, Vector2(600, 330))
				_specimen.state = _specimen.State.PATROL
				_specimen._until_step = 0.0
				_map.footprints.clear()
				_steps_heard = 0
				_specimen.footstep.connect(func(_o: Vector2, _r: float) -> void: _steps_heard += 1)
				_start("walking")
		"walking":
			# Let it move for a second without the per-tick freeze.
			if _elapsed() >= 60:
				_check(_steps_heard >= 1, "a moving specimen makes footsteps (%d)" % _steps_heard)
				_check(not _map.footprints.is_empty(), "nearby specimen footsteps appear on the map")
				_finish()
	return false


var _steps_heard: int = 0


func _chase_by_noise() -> void:
	_place(_specimen, Vector2(700, 330))
	_place(_player, Vector2(900, 330))
	_specimen.state = _specimen.State.CHASE
	_specimen.last_known_position = Vector2(800, 330)
	_specimen._time_without_sight = 1.5
	_specimen.hear_noise(Vector2(900, 330), 200.0)
	_check(_specimen.state == _specimen.State.CHASE, "noise keeps the chase alive")
	_check(_specimen.last_known_position.distance_to(Vector2(900, 330)) < 20.0, "noise refreshes the chase target")
	_check(_specimen._time_without_sight == 0.0, "noise resets the lost-contact timer")


func _steps_on_map() -> void:
	_place(_player, Vector2(560, 330))
	_check(_map.add_creature_step(Vector2(700, 330), 170.0), "step 140px away in the open is heard")
	_check(_map._red.has(&"Corridor"), "a heard step marks its room red")
	_check(_map.footprints.size() == 1 and _map.echoes[-1].creature, "heard step leaves a footprint and a creature ring")
	_check(not _map.add_creature_step(Vector2(1000, 330), 170.0), "step 440px away is not heard")
	_place(_player, Vector2(238, 200))
	_check(not _map.add_creature_step(Vector2(238, 300), 170.0), "a wall or closed door muffles a 100px step")
	_check(_map.add_creature_step(Vector2(238, 260), 170.0), "a muffled step still carries at close range")


func _setup() -> void:
	_player = _main.get_node("Player")
	_specimen = _main.get_node("Specimen01")
	_second = _main.get_node("Specimen02")
	_health = _player.get_node("Health")
	_map = _main.get_node("MapKnowledge")
	_door = _main.get_node("Bunker/SecurityDoor")
	_check(not "vision_distance" in _specimen, "specimen has no vision setting")
	_start("closed")


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
