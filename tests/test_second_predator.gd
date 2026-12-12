extends SceneTree
## Outside spawn and Specimen 02: the player starts outside the bunker, Specimen 02 patrols the lower level and stays
## below the closed Maintenance hatch, hears the player, lands hits through the same health rules, and a kill ends the run.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_second_predator.gd

const LOWER_LEVEL_TOP := 693.0

var _main: Node
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _second: CharacterBody2D
var _failures: int = 0
var _tick: int = 0
var _phase: String = "setup"
var _phase_start: int = 0
var _start_position: Vector2
var _visited: Dictionary = {}
var _left_lower_level: bool = false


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


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _phase != "setup" and _phase != "done":
		_place(_specimen, Vector2(890, 120))
		_specimen.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"patrol":
			_visited[Vector2i((_second.global_position / 120.0).floor())] = true
			if _second.global_position.y < LOWER_LEVEL_TOP:
				_left_lower_level = true
			if _elapsed() == 60 * 40:
				_check(_second.global_position.distance_to(_start_position) > 1.0 or _visited.size() >= 4,
					"Specimen 02 patrols (visited %d cells)" % _visited.size())
				_check(_visited.size() >= 4, "patrol covers the lower level (visited %d cells)" % _visited.size())
				_check(not _left_lower_level, "Specimen 02 stays below the closed hatch")
				_check(_second.state == _second.State.PATROL or _second.state == _second.State.RETURN_TO_PATROL,
					"nothing disturbs it while the player is outside (state %s)" % _second.State.keys()[_second.state])
				_place(_second, Vector2(700, 777))
				_second.state = _second.State.PATROL
				_place(_player, Vector2(400, 777))
				_player.emit_signal("noise_emitted", _player.global_position, 300.0)
				_check(_second.state == _second.State.INVESTIGATE, "Specimen 02 hears the player")
				_start("hit")
		"hit":
			if _player.health.health < _player.health.maximum_health:
				_check(is_equal_approx(_player.health.health, _player.health.maximum_health * 0.5), "its hit takes half health")
				_check(_second.is_recovering_from_strike(), "Specimen 02 pauses after the hit")
				_check(not _main.end_screen.is_open(), "first hit does not end the run")
				_start("kill")
			elif _elapsed() > 600:
				_check(false, "Specimen 02 never reached the player")
				_finish()
		"kill":
			if _main.end_screen.is_open():
				_check(_main.end_screen._title.text == "YOU DID NOT SURVIVE", "second hit from Specimen 02 ends the run")
				_check(_second.process_mode == Node.PROCESS_MODE_DISABLED, "Specimen 02 frozen on the end screen")
				_finish()
			elif _elapsed() > 900:
				_check(false, "Specimen 02 never landed the second hit")
				_finish()
	return false


func _setup() -> void:
	_player = _main.get_node("Player")
	_specimen = _main.get_node("Specimen01")
	_second = _main.get_node("Specimen02")
	var map: Node = _main.get_node("MapKnowledge")
	_check(map.room_at(_player.global_position) == &"Outside", "player spawns outside (%s)" % map.room_at(_player.global_position))
	_check(not _main.get_node("Bunker/EntranceDoor").is_open, "bunker entrance starts closed")
	_check(_main.predators.size() == 2, "encounter drives two predators (got %d)" % _main.predators.size())
	_start_position = _second.global_position
	_start("patrol")


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
