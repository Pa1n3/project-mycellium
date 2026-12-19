extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Shuffles toward the player (or the last thing it perceived). Starts a combo when it sees the player in range.
## Goes home past its leash, or after losing the player for `give_up_seconds` at the last known spot.

var _unseen: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_unseen = 0.0


func physics_update(delta: float) -> void:
	if lunger.beyond_leash():
		request(&"Return")
		return
	if lunger.sees_player():
		lunger.remember_player()
		_unseen = 0.0
		if lunger.in_engage_range():
			request(&"Windup")
			return
	else:
		_unseen += delta
		if lunger.consume_heard():
			lunger.investigate(lunger.heard_position)
			_unseen = 0.0
	var arrived := lunger.walk_toward(lunger.last_known, delta, 20.0)
	if arrived and _unseen >= lunger.stats.give_up_seconds:
		request(&"Return")
