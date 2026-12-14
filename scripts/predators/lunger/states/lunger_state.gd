extends "res://scripts/core/state_machine/state.gd"
## Base for Lunger states: typed access to the Lunger body and its stats.

const LungerBody = preload("res://scripts/predators/lunger/lunger.gd")

var lunger: LungerBody:
	get:
		return actor as LungerBody
