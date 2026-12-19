extends SceneTree
## Captures lit frames of the Lunger test room: idle view, mid-windup, and with the debug overlay on.
## godot --path . --resolution 1280x720 --script res://tools/capture_lunger_room.gd -- <out_dir>

var _room: Node


func _initialize() -> void:
	_room = (load("res://scenes/test_rooms/lunger_test_room.tscn") as PackedScene).instantiate()
	root.add_child(_room)
	current_scene = _room
	_capture.call_deferred()


func _shot(out_dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func _capture() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var player: CharacterBody2D = _room.get_node("Player")
	var lunger: CharacterBody2D = _room.get_node("Lunger")
	for i in 20:
		await physics_frame
	await _shot(out_dir, "start")
	player.global_position = Vector2(330, 400)
	player.reset_physics_interpolation()
	for i in 40:
		await physics_frame
		if lunger.state_name() == &"Windup":
			break
	for i in 30:
		await physics_frame
	print("state ", lunger.state_name(), " body visible ", lunger.body_visual.visible, " light ", player.combat.light_level_at(lunger.global_position))
	await _shot(out_dir, "windup")
	lunger.set_debug_enabled(true)
	for i in 30:
		await physics_frame
	await _shot(out_dir, "debug")
	quit()
