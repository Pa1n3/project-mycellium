extends Node
## Autoload `GameSettings`: player options persisted to user://settings.cfg and applied on load and change.

signal changed

const PATH := "user://settings.cfg"

var master_volume: float = 80.0
var fullscreen: bool = false
var vsync: bool = true
var start_in_lock_mode: bool = false


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) != OK:
		return
	master_volume = clampf(float(config.get_value("audio", "master_volume", master_volume)), 0.0, 100.0)
	fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
	vsync = bool(config.get_value("display", "vsync", vsync))
	start_in_lock_mode = bool(config.get_value("gameplay", "start_in_lock_mode", start_in_lock_mode))


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "vsync", vsync)
	config.set_value("gameplay", "start_in_lock_mode", start_in_lock_mode)
	config.save(PATH)


func apply() -> void:
	AudioServer.set_bus_mute(0, master_volume <= 0.0)
	if master_volume > 0.0:
		AudioServer.set_bus_volume_db(0, linear_to_db(master_volume / 100.0))
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


func set_option(key: StringName, value: Variant) -> void:
	set(key, value)
	apply()
	save_settings()
	changed.emit()
