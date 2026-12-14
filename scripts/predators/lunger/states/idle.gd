extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Standing at home. Seeing the player or hearing a loud sound wakes it.


func enter(_msg: Dictionary = {}) -> void:
	lunger.stop()


func physics_update(_delta: float) -> void:
	if lunger.sees_player():
		lunger.remember_player()
		request(&"Alert")
	elif lunger.consume_heard():
		lunger.investigate(lunger.heard_position)
		request(&"Alert")
