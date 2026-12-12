extends Resource
## One kind of carried item. Instances live in resources/items/*.tres.

enum Effect { NONE, HEAL, RECHARGE_FLASHLIGHT }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export_range(1, 99, 1) var max_stack: int = 1
@export var effect: Effect = Effect.NONE
## Health restored (HEAL) or battery charge restored in percent (RECHARGE_FLASHLIGHT).
@export_range(0.0, 500.0, 1.0) var amount: float = 0.0
@export var color := Color(0.8, 0.8, 0.8)
