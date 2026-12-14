extends "res://scripts/predators/lunger/states/lunger_state.gd"
## Walks back to its home point. Re-engages only if it sees the player inside its leash area.


func physics_update(delta: float) -> void:
	if lunger.sees_player() and lunger.player_within_leash() and not lunger.beyond_leash():
		lunger.remember_player()
		request(&"Alert")
		return
	if lunger.walk_toward(lunger.home, delta, 8.0):
		lunger.has_last_known = false
		request(&"Idle")
