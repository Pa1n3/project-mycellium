extends Resource
## One kind of carried item. Instances live in resources/items/*.tres.

const Weapon = preload("res://scripts/combat/weapon_definition.gd")

## AMMO is spent by reloading, never by clicking it in the bag.
enum Effect { NONE, HEAL, RECHARGE_FLASHLIGHT, AMMO }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export_range(1, 99, 1) var max_stack: int = 1
@export var effect: Effect = Effect.NONE
## Health restored (HEAL) or battery charge restored in percent (RECHARGE_FLASHLIGHT).
@export_range(0.0, 500.0, 1.0) var amount: float = 0.0
## Set on a weapon: picking it up equips it instead of filling a bag slot.
@export var weapon: Weapon
@export var color := Color(0.8, 0.8, 0.8)
