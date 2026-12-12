extends Area2D
## Lab terminal. Once powered, holding E copies the cure research. Releasing E, leaving reach, or taking a hit
## pauses the download without losing progress. Downloading pulses loud noise. Completion also issues the keycard.

signal download_completed
signal noise_emitted(origin: Vector2, radius: float)

@export_range(0.5, 30.0, 0.1) var download_seconds: float = 6.0
@export var noise_radius: float = 380.0
@export_range(0.2, 10.0, 0.1) var noise_interval_seconds: float = 2.0
@export var reach_distance: float = 72.0

var powered: bool = false
var progress: float = 0.0
var downloading: bool = false
var completed: bool = false
var _player: Node2D
var _until_noise: float = 0.0

@onready var _screen: Polygon2D = $Screen
@onready var _bar: Polygon2D = $Progress


func _ready() -> void:
	_refresh_visuals()


func set_powered(on: bool) -> void:
	powered = on
	_refresh_visuals()


func get_interaction_prompt() -> String:
	if completed:
		return ""
	if not powered:
		return "Terminal has no power"
	if downloading:
		return "Downloading cure research %d%%  (keep holding E)" % roundi(progress / download_seconds * 100.0)
	return "[Hold E] Download cure research%s" % (" %d%%" % roundi(progress / download_seconds * 100.0) if progress > 0.0 else "")


func interact() -> void:
	if completed or not powered:
		return
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if not downloading:
		downloading = true
		_until_noise = 0.0


func interrupt() -> void:
	downloading = false


func _physics_process(delta: float) -> void:
	if not downloading:
		return
	if not Input.is_action_pressed("interact") or not is_instance_valid(_player) \
			or _player.global_position.distance_to(global_position) > reach_distance:
		downloading = false
		return
	_until_noise -= delta
	if _until_noise <= 0.0:
		_until_noise = noise_interval_seconds
		noise_emitted.emit(global_position, noise_radius)
	progress = minf(download_seconds, progress + delta)
	_refresh_visuals()
	if progress >= download_seconds:
		downloading = false
		completed = true
		_refresh_visuals()
		download_completed.emit()


func _refresh_visuals() -> void:
	if _screen == null:
		return
	_screen.color = Color(0.10, 0.12, 0.13) if not powered else (Color(0.35, 0.95, 0.55) if completed else Color(0.30, 0.72, 0.85))
	_bar.scale.x = progress / download_seconds
