extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Pause between dashes (`reaim_seconds`; skipped when it is 0) with a visible twitch toward the new direction. It aims
## at the player's current position, no prediction, and locks `aim_lock_lead_seconds` before the pause ends.

var _index: int = 1
var _elapsed: float = 0.0


func enter(msg: Dictionary = {}) -> void:
	_index = int(msg.get("index", 1))
	_elapsed = 0.0
	lunger.stop()
	lunger.track_aim()


func physics_update(delta: float) -> void:
	_elapsed += delta
	var duration := lunger.stats.reaim_seconds
	if _elapsed <= duration - lunger.stats.aim_lock_lead_seconds:
		lunger.track_aim()
	# Guard a zero duration: dividing by it would make the twitch angle NaN and stop the body from drawing.
	lunger.twitch(clampf(_elapsed / duration, 0.0, 1.0) if duration > 0.0 else 1.0)
	if _elapsed >= duration:
		request(&"Dash", {"index": _index + 1})


func exit() -> void:
	lunger.set_swell(0.0)
