extends SceneTree
## Mouse-wheel region cycling check for the combat lock.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_region_wheel.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

var _main: Node
var _failures: int = 0
var _frames: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		_run()
		print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
		quit(1 if _failures > 0 else 0)
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)


func _run() -> void:
	var combat: Node = _main.find_child("CombatController", true, false)
	var target: Node = _main.find_child("CombatTarget", true, false)
	_check(combat != null and target != null, "main scene has CombatController and CombatTarget")
	if combat == null or target == null:
		return
	var count: int = target.anatomy.regions.size()
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(combat.selected_region == 0, "wheel does nothing without a lock")
	combat.target = target
	combat.selected_region = 0
	_check(combat.has_lock(), "forced lock is valid")
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(combat.selected_region == 1, "wheel down selects next region (got %d)" % combat.selected_region)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(combat.selected_region == count - 1, "wheel up wraps to last region (got %d)" % combat.selected_region)
	_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(combat.selected_region == 0, "wheel down wraps to first region (got %d)" % combat.selected_region)
