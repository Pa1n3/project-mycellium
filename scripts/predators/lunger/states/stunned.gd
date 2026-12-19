extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Dazed after a dash hit a wall, door, glass or barricade.

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	lunger.stop()
	lunger.set_slumped(true)


func physics_update(delta: float) -> void:
	_elapsed += delta
	lunger.body_visual.rotation += sin(_elapsed * 18.0) * 0.04
	if _elapsed >= lunger.stats.stun_seconds:
		request(&"Cooldown")


func exit() -> void:
	lunger.set_slumped(false)
