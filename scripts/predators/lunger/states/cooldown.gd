extends "res://scripts/predators/lunger/states/lunger_state.gd"
## No new combo for `cooldown_seconds`, shown by a dim, pulsing body (it is spent). It keeps watching and shuffles after the player, giving them time to
## reposition or leave.

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0


func physics_update(delta: float) -> void:
	_elapsed += delta
	lunger.set_tired(1.0 - _elapsed / lunger.stats.cooldown_seconds)
	if lunger.beyond_leash():
		request(&"Return")
		return
	if lunger.sees_player():
		lunger.remember_player()
	if lunger.has_last_known:
		lunger.walk_toward(lunger.last_known, delta, 20.0)
	if _elapsed >= lunger.stats.cooldown_seconds:
		request(&"Alert")


func exit() -> void:
	lunger.set_tired(0.0)
