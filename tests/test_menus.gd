extends SceneTree
## Pause menu, Esc layering, settings persistence and main-menu flow.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_menus.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour. Restores the player's saved settings afterwards.

var _main: Node
var _pause: Node
var _combat: Node
var _failures: int = 0
var _frame: int = 0
var _saved: Dictionary = {}


func _initialize() -> void:
	var settings: Node = root.get_node("GameSettings")
	for key: StringName in [&"master_volume", &"fullscreen", &"vsync", &"start_in_lock_mode"]:
		_saved[key] = settings.get(key)
	settings.set(&"start_in_lock_mode", false)
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main


func _process(_delta: float) -> bool:
	_frame += 1
	match _frame:
		3: _step_pause()
		6: _step_resume()
		9: _step_lock_cancel_first()
		12: _step_settings()
		15: _step_main_menu()
		20: _step_menu_loaded()
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event, true)


func _step_pause() -> void:
	_pause = _main.get_node_or_null("PauseMenu")
	_combat = _main.find_child("CombatController", true, false)
	_check(_pause != null, "main scene has PauseMenu")
	_check(_pause != null and _pause.get_index() == 0, "PauseMenu is the first child")
	_escape()
	_check(paused, "Esc pauses the game")
	_check(_pause.is_open(), "Esc shows the pause menu")


func _step_resume() -> void:
	_escape()
	_check(not paused, "second Esc resumes")
	_check(not _pause.is_open(), "pause menu hidden after resume")


func _step_lock_cancel_first() -> void:
	_combat.target = _main.find_child("CombatTarget", true, false)
	_check(_combat.has_lock(), "forced lock is valid")
	_escape()
	_check(not _combat.has_lock(), "Esc cancels combat lock first")
	_check(not paused, "Esc used by the lock does not also pause")


func _step_settings() -> void:
	var settings: Node = root.get_node("GameSettings")
	settings.set_option(&"master_volume", 35.0)
	settings.set(&"master_volume", 0.0)
	settings.load_settings()
	_check(is_equal_approx(float(settings.get(&"master_volume")), 35.0), "volume persists through save and load")
	_check(not AudioServer.is_bus_mute(0), "non-zero volume leaves Master unmuted")
	settings.set_option(&"master_volume", 0.0)
	_check(AudioServer.is_bus_mute(0), "zero volume mutes Master")
	_escape()
	_check(paused, "paused again before main menu")
	_pause._to_main_menu()


func _step_main_menu() -> void:
	_check(not paused, "leaving to main menu unpauses")


func _step_menu_loaded() -> void:
	var scene := current_scene
	_check(scene != null and scene.scene_file_path == "res://scenes/ui/main_menu.tscn",
		"Main menu button loads main_menu.tscn (got %s)" % (scene.scene_file_path if scene != null else "null"))
	var settings: Node = root.get_node("GameSettings")
	for key: StringName in _saved:
		settings.set(key, _saved[key])
	settings.save_settings()
	settings.apply()
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
