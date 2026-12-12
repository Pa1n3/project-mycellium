extends CanvasLayer
## Corner minimap (always on) and full-screen map (M). Neither pauses the game.

const MapKnowledge = preload("res://scripts/map/map_knowledge.gd")
const MapView = preload("res://scripts/map/map_view.gd")
const Style = preload("res://scripts/ui/menu_style.gd")

var corner: MapView
var full: Control
var _full_view: MapView


func _ready() -> void:
	layer = 6
	corner = MapView.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.offset_left = -244.0
	corner.offset_right = -24.0
	corner.offset_top = 88.0
	corner.offset_bottom = 228.0

	full = Control.new()
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(full)
	full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 80.0
	column.offset_right = -80.0
	column.offset_top = 60.0
	column.offset_bottom = -60.0
	column.add_child(Style.label("BUNKER MAP  [M]", 18))
	column.add_child(Style.label("Yellow: no creature detected, never guaranteed safe.   Red: creature detected, and rooms it can reach freely.",
		12, Style.MUTED))
	_full_view = MapView.new()
	_full_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_full_view.line_scale = 2.0
	column.add_child(_full_view)
	full.hide()


func configure(knowledge: MapKnowledge, player: Node2D, doors: Array[Node2D], objective: Callable) -> void:
	corner.configure(knowledge, player, doors, objective)
	_full_view.configure(knowledge, player, doors, objective)


func toggle_full() -> void:
	full.visible = not full.visible
	corner.visible = not full.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_map"):
		toggle_full()
		get_viewport().set_input_as_handled()
	elif full.visible and event.is_action_pressed("ui_cancel"):
		toggle_full()
		get_viewport().set_input_as_handled()
