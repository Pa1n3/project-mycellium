extends CanvasLayer
## In-game pause overlay. Esc opens it only when no other node used Esc first (rest menu, sleep summary, combat lock),
## so it must sit early in the main scene's child order. Runs while the tree is paused.

const Style = preload("res://scripts/ui/menu_style.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

## Set by the encounter at the end of a run so Esc and focus loss no longer pause over the end screen.
var blocked: bool = false
## Callable() -> String for the current objective line; optional.
var objective_provider: Callable
var _root: Control
var _resume: Button
var _objective: Label
var _settings: SettingsPanel


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Style.centered_column(_root)
	column.add_child(Style.label("PAUSED", 24))
	_objective = Style.label("", 14, Style.MUTED)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(240.0, 0.0)
	column.add_child(_objective)
	_resume = Style.button("Resume", resume)
	column.add_child(_resume)
	column.add_child(Style.button("Settings", _open_settings))
	column.add_child(Style.button("Main menu", _to_main_menu))
	column.add_child(Style.button("Exit game", _exit_game))
	_settings = SettingsPanel.new()
	add_child(_settings)
	_settings.closed.connect(Style.focus.bind(_resume))
	_root.hide()


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open() or blocked:
		return
	_objective.text = ("Objective: " + str(objective_provider.call())) if objective_provider.is_valid() else ""
	_objective.visible = not _objective.text.is_empty()
	get_tree().paused = true
	_root.show()
	Style.focus.call_deferred(_resume)


func resume() -> void:
	_settings.hide()
	_root.hide()
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if blocked or not event.is_action_pressed("ui_cancel"):
		return
	if _settings.visible:
		_settings.close()
	elif is_open():
		resume()
	else:
		open()
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not is_open():
		open()


func _open_settings() -> void:
	_settings.open()


func _to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


func _exit_game() -> void:
	get_tree().quit()
