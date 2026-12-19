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
		_place(_second, Vector2(840, 1800))
		_second.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"closed":
			if _elapsed() == 3:
				_check(not _sensed_at(Vector2(800, 460), Vector2(1000, 460)), "blind: a silent player 200px away in the open is not sensed")
				_check(_sensed_at(Vector2(800, 460), Vector2(870, 460)), "smells a player 70px away in the open")
				_check(not _sensed_at(Vector2(240, 395), Vector2(240, 449)), "closed bulkhead blocks smell")
				_check(not _sensed_at(Vector2(320, 395), Vector2(320, 449)), "glass blocks smell")
				_door.interact()
				_start("open")
		"open":
			if _elapsed() == 3:
				_check(_sensed_at(Vector2(240, 395), Vector2(240, 449)), "open bulkhead lets the scent through")
				_check(not _sensed_at(Vector2(180, 320), Vector2(420, 460)), "not bleeding: no long-range smell")
				_health.take_hit()
				_check(_health.is_bleeding(), "a landed hit starts bleeding")
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				_check(_sensed_at(Vector2(180, 320), Vector2(420, 460)), "bleeding player smelled from far through the open door")
				_door.interact()
				_start("bleed_closed")
		"bleed_closed":
			if _elapsed() == 3:
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				_check(not _sensed_at(Vector2(180, 320), Vector2(420, 460)), "closed door stops even the blood scent")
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
				_place(_specimen, Vector2(900, 460))
				_place(_player, Vector2(800, 460))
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
				_silhouette_checks()
				_finish()
	return false


var _steps_heard: int = 0


func _chase_by_noise() -> void:
	_place(_specimen, Vector2(800, 460))
	_place(_player, Vector2(1000, 460))
	_specimen.state = _specimen.State.CHASE
	_specimen.last_known_position = Vector2(900, 460)
	_specimen._time_without_sight = 1.5
	_specimen.hear_noise(Vector2(1000, 460), 200.0)
	_check(_specimen.state == _specimen.State.CHASE, "noise keeps the chase alive")
	_check(_specimen.last_known_position.distance_to(Vector2(1000, 460)) < 20.0, "noise refreshes the chase target")
	_check(_specimen._time_without_sight == 0.0, "noise resets the lost-contact timer")


func _steps_on_map() -> void:
	_place(_player, Vector2(860, 460))
	_check(_map.add_creature_step(Vector2(1000, 460), 170.0), "step 140px away in the open is heard")
	_check(_map._red.has(&"UpperHall"), "a heard step marks its room red")
	_check(_map.footprints.size() == 1 and _map.echoes[-1].creature, "heard step leaves a footprint and a creature ring")
	_check(not _map.add_creature_step(Vector2(420, 460), 170.0), "step 440px away is not heard")
	_place(_player, Vector2(240, 359))
	_check(not _map.add_creature_step(Vector2(240, 459), 170.0), "a wall or closed door muffles a 100px step")
	_check(_map.add_creature_step(Vector2(240, 419), 170.0), "a muffled step still carries at close range")


## The silhouette follows the targeting light rule: drawn when in sight and lit, hidden behind walls.
func _silhouette_checks() -> void:
	var silhouette: CanvasItem = _specimen.get_node("Silhouette")
	_place(_player, Vector2(560, 470))
	_player.flashlight.enabled = false
	_place(_specimen, Vector2(720, 470))
	_specimen._update_silhouette()
	_check(silhouette.visible, "specimen in a lit hall in plain sight is drawn")
	_check(silhouette.modulate.a > 0.9, "well-lit specimen is drawn at full strength (%.2f)" % silhouette.modulate.a)
	_check(_player.combat.light_level_at(_specimen.global_position) >= 0.025, "targeting agrees the spot is lit")
	_place(_specimen, Vector2(480, 600))
	_specimen._update_silhouette()
	_check(not silhouette.visible, "specimen behind a wall is not drawn")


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
