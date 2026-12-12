extends RefCounted

const Region = preload("res://scripts/combat/combat_region.gd")

var _observed: Dictionary = {}
var _confirmed: Dictionary = {}


func observe(species: StringName) -> void:
	_observed[species] = true


func confirm(species: StringName, region: StringName) -> void:
	if not _confirmed.has(species):
		_confirmed[species] = {}
	_confirmed[species][region] = true


func knowledge(species: StringName, region: Region) -> String:
	if _confirmed.get(species, {}).has(region.id) and not region.discovery.is_empty():
		return region.discovery
	return "Observed · effect unknown" if _observed.has(species) else "Effect unknown"
