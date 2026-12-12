extends Area2D

signal rest_requested


func get_interaction_prompt() -> String:
	return "[E] Rest"


func interact() -> void:
	rest_requested.emit()
