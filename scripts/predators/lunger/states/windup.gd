extends "res://scripts/predators/lunger/states/lunger_state.gd"
## First tell of a combo: it swells and glows for `first_windup_seconds`, tracking the player, then locks its aim
## `aim_lock_lead_seconds` before the end and launches the first dash.

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	lunger.stop()
	lunger.begin_combo()
	lunger.track_aim()


func physics_update(delta: float) -> void:
	_elapsed += delta
	var duration := lunger.stats.first_windup_seconds
	if _elapsed <= duration - lunger.stats.aim_lock_lead_seconds:
		lunger.track_aim()
	lunger.set_swell(_elapsed / duration)
	if _elapsed >= duration:
		request(&"Dash", {"index": 1})


func exit() -> void:
	lunger.set_swell(0.0)
