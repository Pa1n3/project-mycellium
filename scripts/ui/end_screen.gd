extends CanvasLayer
## Win and loss screen with run stats, Retry, and Main menu. R also restarts (handled by the encounter).

const Style = preload("res://scripts/ui/menu_style.gd")
const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _root: Control
var _title: Label
var _cause: Label
var _stats: Label
var _retry: Button


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.025, 0.03, 0.88)
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Style.centered_column(_root, 10)
	_title = Style.label("", 30)
	column.add_child(_title)
	_cause = Style.label("", 16, Style.MUTED)
	column.add_child(_cause)
	_stats = Style.label("", 15)
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_stats)
	_retry = Style.button("Retry  [R]", _retry_run)
	column.add_child(_retry)
	column.add_child(Style.button("Main menu", _to_main_menu))
	_root.hide()


func is_open() -> bool:
	return _root.visible


func show_result(won: bool, cause: String, stats: PackedStringArray) -> void:
	_title.text = "ESCAPED" if won else "YOU DID NOT SURVIVE"
	_title.add_theme_color_override("font_color", Color(0.55, 0.92, 0.62) if won else Color(0.92, 0.42, 0.34))
	_cause.text = cause
	_stats.text = "\n".join(stats)
	_root.show()
	Style.focus.call_deferred(_retry)


func _retry_run() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)
