extends StaticBody2D


func _ready() -> void:
	for wall in get_children():
		if wall is CollisionPolygon2D and not wall.disabled and wall.get_meta("casts_shadow", true):
			var shape := OccluderPolygon2D.new()
			shape.polygon = wall.polygon
			var occluder := LightOccluder2D.new()
			occluder.name = "%sLightOccluder" % wall.name
			occluder.transform = wall.transform
			occluder.occluder = shape
			add_child(occluder)
