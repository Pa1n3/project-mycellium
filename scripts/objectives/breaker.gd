extends Area2D
## Storage power breaker. One use. Throwing it is loud; the objective tracker reacts to `activated`.

signal activated
signal noise_emitted(origin: Vector2, radius: float)

@export var noise_radius: float = 450.0

var used: bool = false

@onready var _handle: Polygon2D = $Handle
@onready var _lamp: Polygon2D = $Lamp


func get_interaction_prompt() -> String:
	return "" if used else "[E] Restore power"


func interact() -> void:
	if used:
		return
	used = true
	_handle.rotation_degrees = 180.0
	_lamp.color = Color(0.35, 0.95, 0.45)
	noise_emitted.emit(global_position, noise_radius)
	activated.emit()
