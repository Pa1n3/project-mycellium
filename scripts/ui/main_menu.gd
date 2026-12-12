extends Control
## Startup menu: start the bunker encounter, open settings, or quit.

const Style = preload("res://scripts/ui/menu_style.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const GAME_SCENE := "res://scenes/main/main.tscn"

var _start: Button
var _settings: SettingsPanel


func _ready() -> void:
	get_tree().paused = false
	var background := ColorRect.new()
	background.color = Color(0.02, 0.03, 0.03)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Style.centered_column(self, 12)
	column.add_child(Style.label("PROJECT MYCELIUM", 30))
	column.add_child(Style.label("Combat Alpha C0.02", 13, Style.MUTED))
	_start = Style.button("Start", _start_game)
	column.add_child(_start)
	column.add_child(Style.button("Settings", _open_settings))
	column.add_child(Style.button("Exit", _exit_game))
	_settings = SettingsPanel.new()
	add_child(_settings)
	_settings.closed.connect(Style.focus.bind(_start))
	Style.focus.call_deferred(_start)


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible and event.is_action_pressed("ui_cancel"):
		_settings.close()
		get_viewport().set_input_as_handled()


func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _open_settings() -> void:
	_settings.open()


func _exit_game() -> void:
	get_tree().quit()
