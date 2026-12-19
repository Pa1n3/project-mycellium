extends Node
## Player health component. Every predator hit removes `hit_fraction` of maximum health (default half, so two hits
## kill). A landed hit grants a short invulnerability window, shown as a blink, and updates the bottom-left HUD bar.
## A landed hit also starts bleeding for `bleed_seconds`: blind predators smell a bleeding player from far away.
## Any healing (medkit or rest) stops the bleeding.

signal damaged(amount: float, remaining: float)
signal died
signal bleeding_changed(bleeding: bool)

@export var maximum_health: float = 100.0
@export_range(0.05, 1.0, 0.05) var hit_fraction: float = 0.5
@export_range(0.0, 5.0, 0.05) var invulnerable_seconds: float = 1.5
@export_range(0.0, 300.0, 1.0) var bleed_seconds: float = 45.0
@export_range(0.1, 5.0, 0.1) var blood_drop_interval: float = 0.7

var health: float = 0.0
## Testing aid: hits still push the player (knockback) but take no health and cause no bleeding.
var god_mode: bool = false
var _invulnerable_for: float = 0.0
var bleeding_remaining: float = 0.0
var _until_drop: float = 0.0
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


func is_bleeding() -> bool:
	return bleeding_remaining > 0.0


func stop_bleeding() -> void:
	if not is_bleeding():
		return
	bleeding_remaining = 0.0
	_refresh_hud()
	bleeding_changed.emit(false)


func is_invulnerable() -> bool:
	return _invulnerable_for > 0.0


## Restores health. Returns false when dead or already full, so a medkit is not wasted.
func heal(amount: float) -> bool:
	if is_dead() or health >= maximum_health - 0.001 or amount <= 0.0:
		return false
	health = minf(maximum_health, health + amount)
	if is_bleeding():
		stop_bleeding()
	else:
		_refresh_hud()
	return true


## Specimen-style hit: removes `hit_fraction` of maximum health. Returns true when the hit landed (not dead and not
## inside the invulnerability window).
func take_hit() -> bool:
	return take_damage(maximum_health * hit_fraction)


## A hit of a given size (other enemies), with an optional knockback impulse in px/s applied to the body.
## Same invulnerability window, bleeding and death rules as `take_hit`. Returns true when it landed.
func take_damage(raw_amount: float, knockback: Vector2 = Vector2.ZERO) -> bool:
	if is_dead() or is_invulnerable() or raw_amount <= 0.0:
		return false
	if knockback != Vector2.ZERO and _body.has_method("apply_knockback"):
		_body.call("apply_knockback", knockback)
	if god_mode:
		return false
	var amount := minf(health, raw_amount)
	health = maxf(0.0, health - amount)
	if health < 0.001:
		health = 0.0
	_invulnerable_for = invulnerable_seconds
	var was_bleeding := is_bleeding()
	# A fatal hit does not start bleeding.
	bleeding_remaining = 0.0 if is_dead() else bleed_seconds
	_until_drop = 0.0
	_refresh_hud()
	damaged.emit(amount, health)
	if was_bleeding != is_bleeding():
		bleeding_changed.emit(is_bleeding())
	if is_dead():
		_invulnerable_for = 0.0
		_body.modulate.a = 1.0
		died.emit()
	return true


func _physics_process(delta: float) -> void:
	_tick_bleeding(delta)
	if _invulnerable_for <= 0.0:
		return
	_invulnerable_for = maxf(0.0, _invulnerable_for - delta)
	_body.modulate.a = 1.0 if _invulnerable_for <= 0.0 or fmod(_invulnerable_for, 0.2) > 0.1 else 0.35


func _tick_bleeding(delta: float) -> void:
	if not is_bleeding() or is_dead():
		return
	bleeding_remaining = maxf(0.0, bleeding_remaining - delta)
	_until_drop -= delta
	if _until_drop <= 0.0:
		_until_drop = blood_drop_interval
		_drop_blood()
	if not is_bleeding():
		_refresh_hud()
		bleeding_changed.emit(false)
	elif fmod(bleeding_remaining, 1.0) > fmod(bleeding_remaining + delta, 1.0):
		_refresh_hud()


func _drop_blood() -> void:
	var world := _body.get_parent()
	if world == null or not _body is Node2D:
		return
	var drop := Polygon2D.new()
	drop.color = Color(0.45, 0.06, 0.05, 0.85)
	drop.polygon = PackedVector2Array([Vector2(-2, -1.5), Vector2(2, -2), Vector2(2.5, 1.5), Vector2(-1.5, 2)])
	drop.z_index = -1
	world.add_child(drop)
	drop.global_position = (_body as Node2D).global_position + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
	var fade := drop.create_tween()
	fade.tween_interval(20.0)
	fade.tween_property(drop, "modulate:a", 0.0, 10.0)
	fade.tween_callback(drop.queue_free)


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
	_label.offset_right = 344.0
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


func set_god_mode(enabled: bool) -> void:
	god_mode = enabled
	_refresh_hud()


func _refresh_hud() -> void:
	_bar.value = health
	_label.text = "Health %d/%d" % [roundi(health), roundi(maximum_health)]
	if is_bleeding():
		_label.text += "   BLEEDING %ds" % ceili(bleeding_remaining)
	if god_mode:
		_label.text += "   GOD MODE"
	_label.add_theme_color_override("font_color", Color(0.95, 0.45, 0.38) if is_bleeding() else Color(0.93, 0.88, 0.77))
