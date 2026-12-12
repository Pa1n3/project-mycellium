extends Area2D

@onready var _marks: Line2D = $Marks


func _on_predator_entered(_body: Node2D) -> void:
	record_visit()


func visit_radius() -> float:
	return ($Visit.shape as CircleShape2D).radius


func record_visit() -> bool:
	if _marks.visible:
		return false
	_marks.show()
	set_deferred("monitoring", false)
	return true
