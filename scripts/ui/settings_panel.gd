extends Control
## Full-screen settings overlay shared by the main menu and pause menu. Emits `closed` when the player backs out.

signal closed

const Style = preload("res://scripts/ui/menu_style.gd")

var _volume: HSlider
var _volume_value: Label
var _fullscreen: CheckButton
var _vsync: CheckButton
var _lock_mode: CheckButton
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := Style.centered_column(self, 12)
	column.add_child(Style.label("SETTINGS", 22))

	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 10)
	volume_row.add_child(_row_label("Master volume"))
	_volume = HSlider.new()
	_volume.min_value = 0.0
	_volume.max_value = 100.0
	_volume.step = 5.0
	_volume.custom_minimum_size = Vector2(180.0, 0.0)
	_volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume.value_changed.connect(_on_volume_changed)
	volume_row.add_child(_volume)
	_volume_value = Style.label("", 15, Style.MUTED)
	_volume_value.custom_minimum_size = Vector2(44.0, 0.0)
	volume_row.add_child(_volume_value)
	column.add_child(volume_row)

	_fullscreen = _toggle(column, "Fullscreen", &"fullscreen")
	_vsync = _toggle(column, "V-Sync", &"vsync")
	_lock_mode = _toggle(column, "Start in Lock aim mode", &"start_in_lock_mode")
	_back = Style.button("Back", close)
	column.add_child(_back)
	visibility_changed.connect(_on_visibility_changed)
	hide()


func open() -> void:
	show()


func close() -> void:
	hide()
	closed.emit()


func _row_label(text: String) -> Label:
	var item := Style.label(text, 15)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.custom_minimum_size = Vector2(190.0, 0.0)
	return item


func _toggle(column: VBoxContainer, text: String, key: StringName) -> CheckButton:
	var item := CheckButton.new()
	item.text = text
	item.add_theme_font_size_override("font_size", 15)
	item.toggled.connect(func(on: bool) -> void: GameSettings.set_option(key, on))
	column.add_child(item)
	return item


func _on_volume_changed(value: float) -> void:
	_volume_value.text = "%d%%" % roundi(value)
	if not is_equal_approx(value, GameSettings.master_volume):
		GameSettings.set_option(&"master_volume", value)


func _on_visibility_changed() -> void:
	if not visible:
		return
	_volume.set_value_no_signal(GameSettings.master_volume)
	_volume_value.text = "%d%%" % roundi(GameSettings.master_volume)
	_fullscreen.set_pressed_no_signal(GameSettings.fullscreen)
	_vsync.set_pressed_no_signal(GameSettings.vsync)
	_lock_mode.set_pressed_no_signal(GameSettings.start_in_lock_mode)
	Style.focus.call_deferred(_back)
