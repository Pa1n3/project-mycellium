extends SceneTree
## Renders the bunker floor plan (unlit) plus markers from main.tscn to a PNG.
## godot --path . --script res://tools/render_layout.gd -- <out.png>


func _initialize() -> void:
	var out_path: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://layout.png"
	var bunker: Node2D = (load("res://scenes/world/bunker_test.tscn") as PackedScene).instantiate()
	root.add_child(bunker)
	var main: Node = (load("res://scenes/main/main.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
	var marks := Node2D.new()
	root.add_child(marks)
	for path: String in ["Player", "Specimen01", "Specimen02", "ShelterBed", "ShelterEvidence"]:
		_mark(marks, (main.get_node(path) as Node2D).position, Color.WHITE if path == "Player" else Color.RED, path)
	for group: String in ["Patrol", "PatrolLower", "Pickups", "ObjectiveProps"]:
		for child: Node2D in main.get_node(group).get_children():
			var color := Color.ORANGE if group.begins_with("Patrol") else (Color.GREEN if group == "Pickups" else Color.GOLD)
			_mark(marks, child.position, color, child.name)
	main.free()
	var camera := Camera2D.new()
	camera.position = Vector2(600, 940)
	camera.zoom = Vector2.ONE * 0.55
	root.add_child(camera)
	camera.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_path)
	quit()


func _mark(parent: Node2D, at: Vector2, color: Color, text: String) -> void:
	var dot := Polygon2D.new()
	dot.color = color
	dot.polygon = PackedVector2Array([Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)])
	dot.position = at
	parent.add_child(dot)
	var label := Label.new()
	label.text = text
	label.position = at + Vector2(6, -8)
	label.add_theme_font_size_override("font_size", 10)
	label.modulate = color
	parent.add_child(label)
