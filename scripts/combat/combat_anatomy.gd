extends Node

signal defeated

const Region = preload("res://scripts/combat/combat_region.gd")

@export var regions: Array[Region] = []
@export var maximum_health := 108.0

var health := 0.0
## Scales injury from hits; a creature raises it while exposed (for example the Lunger's recovery window).
var damage_multiplier: float = 1.0
var region_hits: Dictionary = {}
var _impairments: Dictionary = {}


func _ready() -> void:
	health = maximum_health


func is_defeated() -> bool:
	return health <= 0.0


## `weapon_multiplier` scales the injury by the weapon that landed the hit.
func apply_hit(region: Region, minute: float, weapon_multiplier: float = 1.0) -> Dictionary:
	if is_defeated() or not regions.has(region):
		return {}
	region_hits[region.id] = int(region_hits.get(region.id, 0)) + 1
	if not region.effect.is_empty() and region.duration_minutes > 0.0:
		_impairments[region.effect] = {
			"amount": region.magnitude,
			"until": minute + region.duration_minutes,
		}
	var damage := minf(health, region.injury * damage_multiplier * weapon_multiplier)
	health -= damage
	if is_defeated():
		defeated.emit()
	return {"effect": region.effect, "damage": damage, "defeated": is_defeated()}


func impairment(effect: StringName, minute: float) -> float:
	var active: Dictionary = _impairments.get(effect, {})
	return float(active.amount) if not active.is_empty() and minute < float(active.until) else 0.0


func active_summary(minute: float) -> String:
	var lines := PackedStringArray()
	for effect in _impairments:
		var active: Dictionary = _impairments[effect]
		if minute < float(active.until):
			lines.append("%s %.1fm" % [effect, float(active.until) - minute])
	return ", ".join(lines) if not lines.is_empty() else "—"
