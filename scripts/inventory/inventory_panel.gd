extends Control
## Real-time inventory overlay (I). The game keeps running while it is open. "Main" lists carried gear and its
## status; "Bag" lists item stacks, and clicking one uses it.

const Item = preload("res://scripts/inventory/item_definition.gd")
const Inventory = preload("res://scripts/inventory/inventory.gd")
const Style = preload("res://scripts/ui/menu_style.gd")

var _inventory: Inventory
var _battery: Node
var _combat: Node
var _flashlight: PointLight2D
var _flashlight_status: Label
var _weapon_status: Label
var _grid: GridContainer
var _feedback: Label
var _feedback_remaining: float = 0.0


func configure(inventory: Inventory, battery: Node, combat: Node, flashlight: PointLight2D) -> void:
	_inventory = inventory
	_battery = battery
	_combat = combat
	_flashlight = flashlight
	_inventory.changed.connect(_rebuild_slots)
	_rebuild_slots()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -330.0
	offset_right = -24.0
	offset_top = -170.0
	offset_bottom = 170.0
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel_style())
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	column.add_child(Style.label("INVENTORY  [I]", 18))
	column.add_child(Style.label("The bunker does not wait while you look.", 12, Style.MUTED))
	column.add_child(_section("MAIN"))
	_flashlight_status = _status_label(column)
	_weapon_status = _status_label(column)
	column.add_child(_section("BAG  (click to use)"))
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	column.add_child(_grid)
	_feedback = Style.label("", 13, Color(0.94, 0.76, 0.51))
	column.add_child(_feedback)
	hide()


func toggle() -> void:
	visible = not visible
	if visible:
		_refresh_status()


func show_feedback(text: String) -> void:
	_feedback.text = text
	_feedback_remaining = 2.0


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_status()
	_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
	if _feedback_remaining <= 0.0:
		_feedback.text = ""


func _section(text: String) -> Label:
	var item := Style.label(text, 13, Style.MUTED)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return item


func _status_label(column: VBoxContainer) -> Label:
	var item := Style.label("", 14)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(item)
	return item


func _refresh_status() -> void:
	if _battery == null:
		return
	var charge: float = _battery.charge
	var state := "On" if _flashlight.enabled else ("Dead" if charge <= 0.0 else "Off")
	_flashlight_status.text = "Flashlight   %s   Battery %d%%%s" % [state, roundi(charge), "  LOW" if _battery.is_low() else ""]
	_weapon_status.text = "%s   %s" % [_combat.weapon_label(), _combat.weapon_status()] if _combat.weapon != null else "Weapon   None"


func _rebuild_slots() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for index in range(_inventory.slot_count):
		var entry := _inventory.slot(index)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(88.0, 52.0)
		button.add_theme_font_size_override("font_size", 13)
		if entry.is_empty():
			button.text = "—"
			button.disabled = true
		else:
			var item: Item = entry.item
			button.text = "%s\n×%d" % [item.display_name, int(entry.count)]
			button.tooltip_text = item.description
			button.add_theme_color_override("font_color", item.color)
			button.pressed.connect(_use.bind(index))
		_grid.add_child(button)


func _use(index: int) -> void:
	var entry := _inventory.slot(index)
	if entry.is_empty():
		return
	var item: Item = entry.item
	if item.effect == Item.Effect.AMMO:
		show_feedback("Press R to reload")
	elif _inventory.use_slot(index):
		show_feedback("Used %s" % item.display_name)
	else:
		show_feedback("%s not needed right now" % item.display_name)
