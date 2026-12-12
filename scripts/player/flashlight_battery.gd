extends Node
## Flashlight battery component. Drains while the beam is on, flickers and dims when low, and cuts the beam when
## empty. Only the main beam uses charge; the short radial spill light stays on.

signal charge_changed(percent: float)
signal depleted

@export_range(0.0, 100.0, 1.0) var starting_charge: float = 100.0
## Seconds of continuous use from 100% to empty.
@export_range(10.0, 1800.0, 1.0) var full_charge_seconds: float = 180.0
@export_range(0.0, 100.0, 1.0) var low_charge_percent: float = 20.0
@export_range(0.0, 1.0, 0.01) var low_charge_energy_scale: float = 0.6

var charge: float = 100.0
var _base_energy: float = 1.0
var _flicker_in: float = 0.0
var _rng := RandomNumberGenerator.new()

var _label: Label

@onready var _flashlight: PointLight2D = $"../Flashlight"
@onready var _hud: CanvasLayer = $"../HUD"


func _ready() -> void:
	charge = starting_charge
	_base_energy = _flashlight.energy
	_rng.randomize()
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 14)
	_hud.add_child(_label)
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 24.0
	_label.offset_top = -84.0
	_label.offset_right = 224.0
	_label.offset_bottom = -66.0
	charge_changed.connect(_refresh_label.unbind(1))
	_apply_energy()
	_refresh_label()


func _refresh_label() -> void:
	_label.text = "Battery %d%%%s" % [ceili(charge), "  LOW" if is_low() else ("  EMPTY" if charge <= 0.0 else "")]
	var color := Color(0.93, 0.78, 0.33)
	if charge <= 0.0:
		color = Color(0.55, 0.55, 0.55)
	elif is_low():
		color = Color(0.92, 0.42, 0.30)
	_label.add_theme_color_override("font_color", color)


func can_power() -> bool:
	return charge > 0.0


func is_low() -> bool:
	return charge > 0.0 and charge <= low_charge_percent


## Restores charge. Returns false when already full, so a battery is not wasted.
func recharge(percent: float) -> bool:
	if charge >= 99.5:
		return false
	charge = minf(100.0, charge + percent)
	_flicker_in = 0.0
	_apply_energy()
	charge_changed.emit(charge)
	return true


func _physics_process(delta: float) -> void:
	if not _flashlight.enabled or charge <= 0.0:
		return
	charge = maxf(0.0, charge - delta * 100.0 / full_charge_seconds)
	if charge <= 0.0:
		_flashlight.enabled = false
		depleted.emit()
	_flicker_in -= delta
	_apply_energy()
	charge_changed.emit(charge)


func _apply_energy() -> void:
	if not is_low():
		_flashlight.energy = _base_energy
		return
	var energy := _base_energy * low_charge_energy_scale
	if _flicker_in <= 0.0:
		_flicker_in = _rng.randf_range(0.05, 0.6)
		if _rng.randf() < 0.35:
			energy *= _rng.randf_range(0.15, 0.5)
	_flashlight.energy = energy
