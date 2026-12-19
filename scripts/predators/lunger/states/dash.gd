extends "res://scripts/predators/lunger/states/lunger_state.gd"
## One straight-line dash. A hit on the player ends the combo (max one hit per combo). Hitting a wall, door, glass
## or barricade ends the combo with a stun. Otherwise it re-aims for the next dash, or recovers after the last.

var _index: int = 1


func enter(msg: Dictionary = {}) -> void:
	_index = int(msg.get("index", 1))
	lunger.begin_dash()


func physics_update(delta: float) -> void:
	match lunger.step_dash(delta):
		&"hit_player":
			lunger.strike_player()
			request(&"Recovery")
		&"wall", &"barricade":
			request(&"Stunned")
		&"done":
			if _index < lunger.stats.dashes_per_combo and lunger.stats.reaim_seconds <= 0.0:
				# No pause between dashes: aim at the player now and chain straight into the next dash.
				lunger.track_aim()
				request(&"Dash", {"index": _index + 1})
			elif _index < lunger.stats.dashes_per_combo:
				request(&"Reaim", {"index": _index})
			else:
				request(&"Recovery")
