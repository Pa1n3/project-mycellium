extends "res://scripts/combat/combat_profile.gd"
## A carried firearm: the combat profile (accuracy, range, fire rate, damage) plus magazine, reload and noise.
## Instances live in resources/weapons/*.tres.

@export var display_name := ""
@export_range(1, 60, 1) var magazine_size: int = 8
@export_range(0.1, 10.0, 0.05) var reload_seconds: float = 1.8
## Item id of the rounds a reload takes from the bag.
@export var ammo_id: StringName
## Audible radius of one shot, in tiles.
@export_range(0.0, 40.0, 0.5) var noise_tiles: float = 8.0
