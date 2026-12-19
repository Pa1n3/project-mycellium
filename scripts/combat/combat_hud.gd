extends CanvasLayer

signal region_chosen(index: int)

const Region = preload("res://scripts/combat/combat_region.gd")

var _frame: PanelContainer
var _title: Label
var _hint: Label
var _feedback: Label
var _fear: Label
var _mode: Label
var _weapon: Label
var _buttons: HBoxContainer


func _ready() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_fear = Label.new()
	_fear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fear.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_fear)
	_fear.anchor_left = 1.0
	_fear.anchor_right = 1.0
	_fear.offset_left = -148.0
	_fear.offset_right = -24.0
	_fear.offset_top = 42.0
	_fear.add_theme_color_override("font_color", Color(0.86, 0.79, 0.71))
	_fear.add_theme_font_size_override("font_size", 14)

	_mode = Label.new()
	_mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_mode)
	_mode.anchor_left = 1.0
	_mode.anchor_right = 1.0
	_mode.offset_left = -188.0
	_mode.offset_right = -24.0
	_mode.offset_top = 62.0
	_mode.add_theme_color_override("font_color", Color(0.76, 0.84, 0.84))
	_mode.add_theme_font_size_override("font_size", 13)
	update_mode(false)

	_weapon = Label.new()
	_weapon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_weapon)
	_weapon.anchor_left = 1.0
	_weapon.anchor_right = 1.0
	_weapon.anchor_top = 1.0
	_weapon.anchor_bottom = 1.0
	_weapon.offset_left = -324.0
	_weapon.offset_right = -24.0
	_weapon.offset_top = -48.0
	_weapon.offset_bottom = -20.0
	_weapon.add_theme_color_override("font_color", Color(0.93, 0.88, 0.77))
	_weapon.add_theme_font_size_override("font_size", 16)

	_frame = PanelContainer.new()
	root.add_child(_frame)
	_frame.anchor_left = 0.5
	_frame.anchor_right = 0.5
	_frame.anchor_top = 1.0
	_frame.anchor_bottom = 1.0
	_frame.offset_left = -290.0
	_frame.offset_right = 290.0
	_frame.offset_top = -166.0
	_frame.offset_bottom = -74.0
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.07, 0.09, 0.10, 0.96)
	background.set_border_width_all(1)
	background.border_color = Color(0.30, 0.40, 0.41, 1.0)
	background.content_margin_left = 10.0
	background.content_margin_right = 10.0
	background.content_margin_top = 7.0
	background.content_margin_bottom = 7.0
	_frame.add_theme_stylebox_override("panel", background)

	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 3)
	_frame.add_child(rows)
	_title = _add_label(rows, 15, Color(0.93, 0.88, 0.77))
	_buttons = HBoxContainer.new()
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_theme_constant_override("separation", 4)
	rows.add_child(_buttons)
	_hint = _add_label(rows, 13, Color(0.76, 0.84, 0.84))
	_feedback = _add_label(rows, 13, Color(0.94, 0.76, 0.51))
	_frame.hide()


func _add_label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func show_target(regions: Array[Region]) -> void:
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	for index in range(regions.size()):
		var button := Button.new()
		button.text = "%d  %s" % [index + 1, regions[index].display_name] if index < 4 else regions[index].display_name
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(region_chosen.emit.bind(index))
		_buttons.add_child(button)
	_frame.show()


func hide_target() -> void:
	_frame.hide()


func update_target(target_name: String, selected: int, target_visible: bool, hint: String, status: String, feedback: String) -> void:
	_title.text = "%s    %s" % [target_name,"LOCKED" if target_visible else "SIGNAL LOST"]
	for index in range(_buttons.get_child_count()):
		(_buttons.get_child(index) as Button).set_pressed_no_signal(index == selected)
	_hint.text = hint
	_feedback.text = "%s   ·   %s" % [feedback, status] if not feedback.is_empty() else status


## Ammo readout in the bottom-right corner; empty text while unarmed.
func update_weapon(text: String) -> void:
	_weapon.text = text


func update_mode(lock_mode: bool) -> void:
	if _mode != null:
		_mode.text = "Aim: Lock mode  [Tab]" if lock_mode else "Aim: Default  [Tab]"


func update_fear(value: float) -> void:
	_fear.text = "Fear %d/100" % roundi(value)
