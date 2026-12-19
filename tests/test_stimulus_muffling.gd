extends SceneTree
## Wall and door muffling of stimuli (resources/core/stimulus_muffling.tres), in the Lunger test room:
## - clear line: full strength; closed door: x0.6; standing barricade: x0.6; each wall: x0.4; more than 2 walls: 0;
## - an open door no longer muffles;
## - a quiet sound (sprint, 210 px) behind a wall does not reach the Specimen; a loud one does, weakened.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_stimulus_muffling.gd

const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")

var _room: Node
var _failures: int = 0


func _initialize() -> void:
	_room = (load("res://scenes/test_rooms/lunger_test_room.tscn") as PackedScene).instantiate()
	root.add_child(_room)
	current_scene = _room
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _strength(from: Vector2, to: Vector2) -> float:
	var space := (_room as Node2D).get_world_2d().direct_space_state
	return StimulusBus.perceived_strength(space, from, to, 100.0)


func _run() -> void:
	var player: CharacterBody2D = _room.get_node("Player")
	var specimen: CharacterBody2D = _room.get_node("Specimen01")
	player.set_controls_locked(true)
	await physics_frame
	await physics_frame

	var clear := _strength(Vector2(100, 450), Vector2(700, 450))
	_check(is_equal_approx(clear, 100.0), "clear line keeps full strength (%.1f)" % clear)
	var door := _strength(Vector2(342, 450), Vector2(342, 600))
	_check(is_equal_approx(door, 60.0), "a closed door muffles to x0.6 (%.1f)" % door)
	var barricade := _strength(Vector2(642, 60), Vector2(642, -100))
	_check(is_equal_approx(barricade, 60.0), "a standing barricade muffles like a door (%.1f)" % barricade)
	var one_wall := _strength(Vector2(250, 450), Vector2(250, 600))
	_check(is_equal_approx(one_wall, 40.0), "one wall muffles to x0.4 (%.1f)" % one_wall)
	var two_walls := _strength(Vector2(250, 450), Vector2(250, 760))
	_check(is_equal_approx(two_walls, 16.0), "two walls muffle to x0.16 (%.1f)" % two_walls)
	var many_walls := _strength(Vector2(250, -60), Vector2(250, 760))
	_check(is_zero_approx(many_walls), "more than two walls: not perceived (%.1f)" % many_walls)

	var welded: Node = _room.get_node("Bunker/WeldedDoor")
	welded.welded = false
	welded.interact()
	for i in 3:
		await physics_frame
	var open_door := _strength(Vector2(342, 450), Vector2(342, 600))
	_check(welded.is_open and is_equal_approx(open_door, 100.0), "an open door does not muffle (%.1f)" % open_door)
	welded.interact()
	for i in 3:
		await physics_frame

	# The Specimen sits in the corridor behind the south wall; sounds come from the room just across it.
	specimen.global_position = Vector2(260, 640)
	specimen.velocity = Vector2.ZERO
	# The door noises above woke it; start the hearing checks from patrol.
	specimen.state = specimen.State.PATROL
	var source := Vector2(260, 490)
	StimulusBus.emit_stimulus(StimulusBus.SOUND, source, 210.0, player)
	_check(specimen.state == specimen.State.PATROL, "a sprint step behind a wall is not heard (state %s)" % specimen.State.keys()[specimen.state])
	StimulusBus.emit_stimulus(StimulusBus.SOUND, source, 600.0, null)
	_check(specimen.state == specimen.State.INVESTIGATE, "a loud sound carries through one wall (state %s)" % specimen.State.keys()[specimen.state])

	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
