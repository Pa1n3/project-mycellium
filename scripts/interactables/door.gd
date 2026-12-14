extends Area2D

signal bulkhead_changed(origin: Vector2, noise_radius: float)

@export var door_name: String = "Bulkhead"
@export var noise_radius := 300.0
## Welded shut: cannot be opened by anyone, and nothing breaks it (a Lunger dash just stuns itself on it).
@export var welded: bool = false

var is_open: bool = false

@onready var blocker: CollisionShape2D = $Blocker/Collision
@onready var panel: Polygon2D = $Panel
@onready var light_occluder: LightOccluder2D = $Blocker/Occluder


func _ready() -> void:
	var half := (blocker.shape as RectangleShape2D).size * 0.5
	var shape := OccluderPolygon2D.new()
	shape.polygon = PackedVector2Array([-half, Vector2(half.x, -half.y),
		half, Vector2(-half.x, half.y)])
	light_occluder.transform = blocker.transform
	light_occluder.occluder = shape


func interact() -> void:
	if welded:
		return
	if is_open and has_overlapping_bodies():
		return
	is_open = not is_open
	blocker.set_deferred("disabled", is_open)
	panel.visible = not is_open
	light_occluder.visible = not is_open
	bulkhead_changed.emit(global_position, noise_radius)


func get_interaction_prompt() -> String:
	if welded:
		return "%s is welded shut" % door_name
	if is_open and has_overlapping_bodies():
		return "%s · Step clear to close" % door_name
	var action := "Close" if is_open else "Open"
	return "[E] %s %s" % [action, door_name]
