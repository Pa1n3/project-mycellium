extends SceneTree
## Floor transfers: the elevator and the stairs fade out, move the player to the linked landing on the other floor,
## and fade back in. Controls lock during the fade, a second request is ignored, the minimap follows the floor, and
## arrival points stay clear of the landing's own reach so one E press does not bounce the player back.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_floor_transfer.gd

var _main: Node
var _player: CharacterBody2D
var _map: Node
var _elevator_down: Area2D
var _elevator_up: Area2D
var _stairs_down: Area2D
var _stairs_up: Area2D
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


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _phase != "setup" and _phase != "done":
		for predator_name: String in ["Specimen01", "Specimen02"]:
			_main.get_node(predator_name).begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"reach":
			if _elapsed() == 2:
				_check(_player._nearest_interactable() == _elevator_down, "standing at the elevator doors offers the elevator")
				_elevator_down.interact()
				_check(_main.is_transferring(), "elevator starts a transfer")
				_check(_player.controls_locked(), "controls lock during the fade")
				_elevator_down.interact()
				_start("riding_down")
		"riding_down":
			if _elapsed() == 5:
				_check(_player.global_position.y < 1000.0, "player stays put while the screen fades out")
			elif _elapsed() == 90:
				_check(not _main.is_transferring(), "transfer finishes")
				_check(not _player.controls_locked(), "controls unlock after the fade")
				_check(_player.global_position.distance_to(_elevator_up.arrival_point()) < 2.0,
					"elevator puts the player at the Level -1 elevator (%s)" % _player.global_position)
				_check(_map.floor_at(_player.global_position) == -1, "player is on Level -1")
				_check(_main.map_overlay.corner.current_floor == -1, "minimap shows Level -1")
				_check(_player._nearest_interactable() != _elevator_up, "arrival point is outside the landing's reach")
				_place(_player, _stairs_up.global_position + Vector2(0, 26))
				_start("stairs_reach")
		"stairs_reach":
			if _elapsed() == 2:
				_check(_player._nearest_interactable() == _stairs_up, "standing on the stairs offers the stairs")
				_stairs_up.interact()
				_start("climbing")
		"climbing":
			if _elapsed() == 90:
				_check(_player.global_position.distance_to(_stairs_down.arrival_point()) < 2.0,
					"stairs put the player on the Ground Floor stair landing (%s)" % _player.global_position)
				_check(_map.floor_at(_player.global_position) == 0, "player is back on the Ground Floor")
				_check(_main.map_overlay.corner.current_floor == 0, "minimap shows the Ground Floor")
				_check(_player._nearest_interactable() != _stairs_down, "stair arrival point is outside the landing's reach")
				_finish()
	return false


func _setup() -> void:
	_player = _main.get_node("Player")
	_map = _main.get_node("MapKnowledge")
	_elevator_down = _main.get_node("Bunker/ElevatorDown")
	_elevator_up = _main.get_node("Bunker/ElevatorUp")
	_stairs_down = _main.get_node("Bunker/StairsDown")
	_stairs_up = _main.get_node("Bunker/StairsUp")
	_check(_map.floor_at(_player.global_position) == 0, "player spawns on the Ground Floor")
	_place(_player, _elevator_down.global_position + Vector2(0, -26))
	_start("reach")


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
