extends RefCounted
## Session bestiary. Visual lock records a species; a hit confirms only that region's effect.

signal changed

const Region = preload("res://scripts/combat/combat_region.gd")

var _observed: Dictionary = {}
var _confirmed: Dictionary = {}
## species -> {"name": String, "regions": Array[Region]}, in first-observed order.
var _species: Dictionary = {}


func observe(species: StringName, display_name: String = "", regions: Array[Region] = []) -> void:
	var is_new := not _observed.has(species)
	_observed[species] = true
	if not _species.has(species):
		_species[species] = {"name": display_name if not display_name.is_empty() else String(species), "regions": regions.duplicate()}
	if is_new:
		changed.emit()


func confirm(species: StringName, region: StringName) -> void:
	if not _confirmed.has(species):
		_confirmed[species] = {}
	var is_new := not (_confirmed[species] as Dictionary).has(region)
	_confirmed[species][region] = true
	if is_new:
		changed.emit()


func is_confirmed(species: StringName, region: StringName) -> bool:
	return (_confirmed.get(species, {}) as Dictionary).has(region)


func knowledge(species: StringName, region: Region) -> String:
	if is_confirmed(species, region.id) and not region.discovery.is_empty():
		return region.discovery
	return "Observed · effect unknown" if _observed.has(species) else "Effect unknown"


## Journal rows: [{"name": String, "regions": [{"name": String, "known": bool, "text": String}]}]
func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for species: StringName in _species:
		var info: Dictionary = _species[species]
		var regions: Array[Dictionary] = []
		for region: Region in info.regions:
			var known := is_confirmed(species, region.id)
			regions.append({"name": region.display_name, "known": known,
				"text": region.discovery if known and not region.discovery.is_empty() else "Effect unknown"})
		rows.append({"name": info.name, "regions": regions})
	return rows
