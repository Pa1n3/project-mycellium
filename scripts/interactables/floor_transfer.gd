extends Area2D
## Elevator car or stair landing. The floors are separate, unconnected areas of one scene; interacting asks the
## encounter (signal up) to move the player to the linked landing on the other floor: fade out, teleport, fade in.

signal transfer_requested(arrival: Vector2)

## The linked landing on the other floor.
@export var destination: NodePath
@export var prompt: String = "Take the elevator"
## Where the player stands after arriving at this landing, relative to it.
@export var arrival_offset: Vector2 = Vector2(0, 40)


func get_interaction_prompt() -> String:
	return "[E] %s" % prompt


func arrival_point() -> Vector2:
	return global_position + arrival_offset


func interact() -> void:
	var target := get_node_or_null(destination) as Area2D
	if target == null or not target.has_method("arrival_point"):
		push_warning("%s has no valid destination" % name)
		return
	transfer_requested.emit(target.call("arrival_point") as Vector2)
