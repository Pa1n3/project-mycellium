extends Area2D
## World pickup. Uses the player's E interaction. The encounter connects `collect_requested`, adds the items to the
## player's inventory, and calls `set_remaining()` with whatever did not fit.

signal collect_requested(pickup: Area2D)

const Item = preload("res://scripts/inventory/item_definition.gd")

@export var item: Item
@export_range(1, 99, 1) var count: int = 1


func _ready() -> void:
	add_to_group("item_pickups")
	if item != null:
		($Marker as Polygon2D).color = item.color


func get_interaction_prompt() -> String:
	if item == null:
		return ""
	return "[E] Take %s%s" % [item.display_name, " ×%d" % count if count > 1 else ""]


func interact() -> void:
	if item != null:
		collect_requested.emit(self)


func set_remaining(remaining: int) -> void:
	count = remaining
	if count <= 0:
		queue_free()
