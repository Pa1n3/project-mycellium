extends SceneTree
## Lock mode check: Tab toggle, auto-lock nearest, aim-direction switching, cancel back to Default.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_lock_mode.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

const Target = preload("res://scripts/combat/combat_target.gd")
const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")

var _main: Node
var _combat: Node
var _player: Node2D
var _near: Target
var _far: Target
var _failures: int = 0
var _frame: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		3: _setup()
		8: _check_auto_lock()
		13: _check_switch()
		18: _check_hysteresis()
		23: _check_cancel()
		28: _finish()
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _dummy(offset: Vector2, id: StringName, regions: Array) -> Target:
	var body := CharacterBody2D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var anatomy: Anatomy = Anatomy.new()
	anatomy.name = "CombatAnatomy"
	anatomy.regions.assign(regions)
	body.add_child(anatomy)
	var target: Target = Target.new()
	target.species_id = id
	target.display_name = String(id)
	target.anatomy = anatomy
	target.reveal_override = true
	target.add_to_group("combat_targets")
	body.add_child(target)
	_main.add_child(body)
	body.global_position = _player.global_position + offset
	return target


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event)


func _aim_at(world_point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _combat.get_canvas_transform() * world_point
	root.push_input(event, true)


func _setup() -> void:
	_combat = _main.find_child("CombatController", true, false)
	_player = _combat.get_parent()
	var real: Target = _main.find_child("CombatTarget", true, false)
	real.remove_from_group("combat_targets")
	_near = _dummy(Vector2(50, 0), &"near_dummy", real.anatomy.regions)
	_far = _dummy(Vector2(0, -75), &"far_dummy", real.anatomy.regions)
	_check(_combat.targeting_mode == _combat.TargetingMode.DEFAULT, "starts in Default mode")
	_check(not _combat.has_lock(), "Default mode does not auto-lock")
	_key(KEY_TAB)
	_check(_combat.targeting_mode == _combat.TargetingMode.LOCK, "Tab switches to Lock mode")


func _check_auto_lock() -> void:
	_check(_combat.target == _near, "Lock mode auto-locks nearest visible enemy (got %s)" % _combat.target)
	_aim_at(_far.global_position)


func _check_switch() -> void:
	_check(_combat.target == _far, "aiming toward the other enemy switches target (got %s)" % _combat.target)
	var between := _player.global_position + ((_near.global_position - _player.global_position).normalized()
		+ (_far.global_position - _player.global_position).normalized()) * 60.0
	_aim_at(between)


func _check_hysteresis() -> void:
	_check(_combat.target == _far, "aim halfway between enemies keeps current target (got %s)" % _combat.target)
	_key(KEY_ESCAPE)


func _check_cancel() -> void:
	_check(_combat.targeting_mode == _combat.TargetingMode.DEFAULT, "Esc in Lock mode returns to Default")
	_check(not _combat.has_lock(), "no lock and no auto-relock after cancel")


func _finish() -> void:
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
