extends SceneTree
## A1 objective chain: props on open floor and reachable, gating order, loud steps draw the specimen,
## hold-to-download pauses on release and on a hit, the lift countdown, boarding wins, and the end screen.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_objectives.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

const SOLID := 1 | 16
const FROZEN_SPOT := Vector2(1100, 640)

var _main: Node
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _specimen2: CharacterBody2D
var _tracker: Node
var _breaker: Node2D
var _terminal: Node2D
var _lift: Node2D
var _failures: int = 0
var _tick: int = 0
var _phase: String = "setup"
var _phase_start: int = 0
var _freeze: bool = false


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
	if _specimen2 != null:
		_place(_specimen2, Vector2(840, 1800))
		_specimen2.begin_strike_recovery()
	if _freeze:
		_place(_specimen, FROZEN_SPOT)
		_specimen.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"reachability":
			if _elapsed() == 2:
				_check_reachability()
				_gating_and_power()
		"noise":
			if _elapsed() == 3:
				_check(_specimen.state != _specimen.State.PATROL,
					"breaker noise draws the specimen (state %s)" % _specimen.State.keys()[_specimen.state])
				_freeze = true
				_place(_player, _terminal.global_position + Vector2(0, 30))
				Input.action_press("interact")
				_terminal.interact()
				_start("download_a")
		"download_a":
			if _elapsed() == 180:
				_check(_terminal.downloading, "holding E keeps downloading")
				Input.action_release("interact")
			elif _elapsed() == 182:
				_check(not _terminal.downloading, "releasing E pauses the download")
				_check(absf(_terminal.progress - 3.0) < 0.1, "progress kept after release (%.2fs)" % _terminal.progress)
				Input.action_press("interact")
				_terminal.interact()
			elif _elapsed() == 190:
				_player.health.take_hit()
				_check(not _terminal.downloading, "taking a hit pauses the download")
				_player.health.heal(100.0)
				_terminal.interact()
				_start("download_b")
		"download_b":
			if _tracker.step == _tracker.Step.CALL_LIFT or _elapsed() > 400:
				Input.action_release("interact")
				_check(_terminal.completed, "download completes after 6s of holding")
				_check(_tracker.has_cure and _tracker.has_keycard, "download gives cure research and keycard")
				_check(_lift.unlocked, "lift unlocked after the download")
				_place(_player, _lift.global_position)
				_lift.interact()
				_check(_tracker.step == _tracker.Step.WAIT_FOR_LIFT, "calling the lift starts the wait")
				_start("lift")
		"lift":
			var end_screen: Node = _main.get_node("EndScreen")
			if end_screen.is_open():
				var seconds := float(_elapsed()) / float(Engine.physics_ticks_per_second)
				_check(seconds >= _lift.arrival_seconds - 0.1, "lift arrives after its countdown (%.2fs)" % seconds)
				_check(_tracker.step == _tracker.Step.DONE, "tracker reaches DONE")
				_check(end_screen._title.text == "ESCAPED", "win screen shows ESCAPED")
				_check(end_screen._stats.text.contains("Hits taken         1"), "stats count the hit taken")
				_check(_main.get_node("PauseMenu").blocked, "pause menu blocked on the end screen")
				_finish()
			elif _elapsed() > 900:
				_check(false, "never boarded (lift state %d)" % _lift.lift_state)
				_finish()
	return false


func _setup() -> void:
	_player = _main.get_node("Player")
	_specimen = _main.get_node("Specimen01")
	_specimen2 = _main.get_node("Specimen02")
	_tracker = _main.get_node("ObjectiveTracker")
	_breaker = _main.get_node("ObjectiveProps/Breaker")
	_terminal = _main.get_node("ObjectiveProps/CureTerminal")
	_lift = _main.get_node("ObjectiveProps/ExitLift")
	var space := _player.get_world_2d().direct_space_state
	for prop: Node2D in [_breaker, _terminal, _lift]:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = prop.global_position
		query.collision_mask = SOLID
		_check(space.intersect_point(query).is_empty(), "%s is on open floor at %s" % [prop.name, prop.global_position])
	_check(_tracker.step == _tracker.Step.RESTORE_POWER, "run starts at RESTORE_POWER")
	for door in _main.get_node("Bunker").get_children():
		if door.has_signal("bulkhead_changed") and not door.is_open:
			door.interact()
	_start("reachability")


func _check_reachability() -> void:
	_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
	var spawn := _player.global_position
	var lower_arrival: Vector2 = _main.get_node("Bunker/ElevatorUp").arrival_point()
	for pair: Array in [[_terminal, spawn], [_lift, spawn], [_breaker, lower_arrival]]:
		var prop: Node2D = pair[0]
		var path: PackedVector2Array = _specimen._navigation.path_between(pair[1], prop.global_position, Callable())
		_check(not path.is_empty() and path[path.size() - 1].distance_to(prop.global_position) < 30.0,
			"%s reachable on its floor with doors open" % prop.name)


func _gating_and_power() -> void:
	_terminal.interact()
	_check(not _terminal.downloading, "terminal refuses to download without power")
	_lift.interact()
	_check(_lift.lift_state == _lift.LiftState.IDLE, "lift refuses to come before the cure")
	# Just outside the Generator door: the breaker noise reaches it through the doorway (walls muffle stimuli).
	_place(_specimen, Vector2(240, 1640))
	_specimen.state = _specimen.State.PATROL
	_breaker.interact()
	_check(_terminal.powered, "breaker powers the terminal")
	_check(_tracker.step == _tracker.Step.DOWNLOAD_CURE, "breaker advances to DOWNLOAD_CURE")
	_breaker.interact()
	_check(_tracker.step == _tracker.Step.DOWNLOAD_CURE, "breaker is single use")
	_start("noise")


func _finish() -> void:
	_phase = "done"
	Input.action_release("interact")
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
