extends Node
## Player health component. Every predator hit removes `hit_fraction` of maximum health (default half, so two hits
## kill). A landed hit grants a short invulnerability window, shown as a blink, and updates the bottom-left HUD bar.

signal damaged(amount: float, remaining: float)
signal died

@export var maximum_health: float = 100.0
@export_range(0.05, 1.0, 0.05) var hit_fraction: float = 0.5
@export_range(0.0, 5.0, 0.05) var invulnerable_seconds: float = 1.5

var health: float = 0.0
var _invulnerable_for: float = 0.0
var _bar: ProgressBar
var _label: Label

@onready var _body: CanvasItem = get_parent() as CanvasItem
@onready var _hud: CanvasLayer = $"../HUD"


func _ready() -> void:
	health = maximum_health
	_build_hud()
	_refresh_hud()


func is_dead() -> bool:
	return health <= 0.0


func is_invulnerable() -> bool:
	return _invulnerable_for > 0.0


## Restores health. Returns false when dead or already full, so a medkit is not wasted.
func heal(amount: float) -> bool:
	if is_dead() or health >= maximum_health - 0.001 or amount <= 0.0:
		return false
	health = minf(maximum_health, health + amount)
	_refresh_hud()
	return true


## Returns true when the hit landed (not dead and not inside the invulnerability window).
func take_hit() -> bool:
	if is_dead() or is_invulnerable():
		return false
	var amount := minf(health, maximum_health * hit_fraction)
	health = maxf(0.0, health - amount)
	if health < 0.001:
		health = 0.0
	_invulnerable_for = invulnerable_seconds
	_refresh_hud()
	damaged.emit(amount, health)
	if is_dead():
		_invulnerable_for = 0.0
		_body.modulate.a = 1.0
		died.emit()
	return true


func _physics_process(delta: float) -> void:
	if _invulnerable_for <= 0.0:
		return
	_invulnerable_for = maxf(0.0, _invulnerable_for - delta)
	_body.modulate.a = 1.0 if _invulnerable_for <= 0.0 or fmod(_invulnerable_for, 0.2) > 0.1 else 0.35


func _build_hud() -> void:
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.77))
	_hud.add_child(_label)
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 24.0
	_label.offset_top = -62.0
	_label.offset_right = 224.0
	_label.offset_bottom = -44.0
	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.max_value = maximum_health
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.72, 0.20, 0.17)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.07, 0.09, 0.10, 0.9)
	back.set_border_width_all(1)
	back.border_color = Color(0.30, 0.40, 0.41)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	_hud.add_child(_bar)
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_left = 24.0
	_bar.offset_top = -40.0
	_bar.offset_right = 224.0
	_bar.offset_bottom = -28.0


func _refresh_hud() -> void:
	_bar.value = health
	_label.text = "Health %d/%d" % [roundi(health), roundi(maximum_health)]
