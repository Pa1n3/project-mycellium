extends Control
## Bestiary journal overlay (B). Real time, like the inventory: the game keeps running while it is open.

const Bestiary = preload("res://scripts/combat/combat_bestiary.gd")
const Style = preload("res://scripts/ui/menu_style.gd")

var _bestiary: Bestiary
var _body: VBoxContainer


func configure(bestiary: Bestiary) -> void:
	_bestiary = bestiary
	_bestiary.changed.connect(_rebuild)
	_rebuild()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 24.0
	offset_right = 384.0
	offset_top = -190.0
	offset_bottom = 190.0
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Style.panel_style())
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(Style.label("BESTIARY  [B]", 18))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 4)
	scroll.add_child(_body)
	hide()


func toggle() -> void:
	visible = not visible
	if visible:
		_rebuild()


func _rebuild() -> void:
	if _body == null or _bestiary == null:
		return
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	var rows := _bestiary.entries()
	if rows.is_empty():
		_body.add_child(_wrapped("No creatures recorded. Lock onto one to observe it.", Style.MUTED, 14))
		return
	for row in rows:
		var known := 0
		for region: Dictionary in row.regions:
			known += 1 if region.known else 0
		_body.add_child(_wrapped("%s   (%d/%d regions confirmed)" % [row.name, known, row.regions.size()], Style.TEXT, 16))
		for region: Dictionary in row.regions:
			_body.add_child(_wrapped("  %s — %s" % [region.name, region.text],
				Color(0.94, 0.76, 0.51) if region.known else Style.MUTED, 13))


func _wrapped(text: String, color: Color, font_size: int) -> Label:
	var item := Style.label(text, font_size, color)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size = Vector2(300.0, 0.0)
	return item
