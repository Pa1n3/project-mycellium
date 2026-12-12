extends RefCounted
## Shared look for the main menu, pause menu and settings panel.

const TEXT := Color(0.93, 0.88, 0.77)
const MUTED := Color(0.76, 0.84, 0.84)
const PANEL := Color(0.07, 0.09, 0.10, 0.96)
const BORDER := Color(0.30, 0.40, 0.41, 1.0)


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_border_width_all(1)
	style.border_color = BORDER
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	return style


## Focus only if the control is still shown in the tree; safe to call deferred across scene changes.
static func focus(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var item := Label.new()
	item.text = text
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	return item


static func button(text: String, pressed: Callable) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size = Vector2(240.0, 38.0)
	item.add_theme_font_size_override("font_size", 16)
	item.pressed.connect(pressed)
	return item


static func centered_column(parent: Control, separation: int = 10) -> VBoxContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	panel.add_child(column)
	return column
