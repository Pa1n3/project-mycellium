extends SceneTree
## Captures in-game frames (real lighting) of main.tscn with the player placed at a few spots.
## godot --path . --script res://tools/capture_main.gd -- <out_dir>

const SPOTS := {
	"yard": Vector2(660, 150),
	"security_office": Vector2(240, 330),
	"upper_hall": Vector2(560, 460),
	"laboratory": Vector2(960, 330),
	"ground_elevator": Vector2(660, 630),
	"ground_stairs": Vector2(60, 560),
	"lower_elevator": Vector2(660, 1470),
	"lower_hall": Vector2(500, 1640),
	"generator": Vector2(240, 1500),
	"staff_changing": Vector2(1080, 1700),
}

var _main: Node


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_capture.call_deferred()


func _capture() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://"
	var player: CharacterBody2D = _main.get_node("Player")
	for predator_name: String in ["Specimen01", "Specimen02"]:
		_main.get_node(predator_name).process_mode = Node.PROCESS_MODE_DISABLED
	for i in 10:
		await physics_frame
	for spot: String in SPOTS:
		player.global_position = SPOTS[spot]
		player.reset_physics_interpolation()
		for i in 12:
			await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, spot])
	quit()
