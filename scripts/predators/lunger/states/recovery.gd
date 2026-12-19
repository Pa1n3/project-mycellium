extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Spent after a combo: slumps for `recovery_seconds` and takes `recovery_damage_multiplier` damage. The punish window.

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	lunger.stop()
	lunger.set_slumped(true)
	lunger.anatomy.damage_multiplier = lunger.stats.recovery_damage_multiplier


func physics_update(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lunger.stats.recovery_seconds:
		request(&"Cooldown")


func exit() -> void:
	lunger.anatomy.damage_multiplier = 1.0
	lunger.set_slumped(false)
