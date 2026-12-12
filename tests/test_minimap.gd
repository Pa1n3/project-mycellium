extends SceneTree
## Minimap: rooms unlock on entry, door state drives room links, noise leaves echoes, detected creatures turn
## their room red and freely connected rooms red-near, everything else discovered stays yellow, red fades after
## the memory window, and M toggles the full map.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_minimap.gd

const Danger = preload("res://scripts/map/map_knowledge.gd").Danger

var _main: Node
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _map: Node
var _security: Node
var _storage_door: Node
var _hatch: Node
var _entrance: Node
var _specimen2: CharacterBody2D
var _failures: int = 0
var _tick: int = 0
var _phase: String = "setup"
var _phase_start: int = 0
var _detect_all: bool = false


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _place(body: CharacterBody2D, point: Vector2) -> void:
	body.global_position = point
	body.velocity = Vector2.ZERO
	body.reset_physics_interpolation()


func _start(phase: String) -> void:
	_phase = phase
	_phase_start = _tick


func _elapsed() -> int:
	return _tick - _phase_start


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _phase != "setup" and _phase != "done":
		_specimen.begin_strike_recovery()
		_place(_specimen2, Vector2(1010, 1060))
		_specimen2.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"start":
			if _elapsed() == 4:
				_check(_map.is_discovered(&"Outside"), "outside discovered at spawn")
				for room in [&"SecurityShelter", &"Storage", &"Laboratory", &"Corridor", &"Maintenance", &"Ventilation",
						&"LowerCorridor", &"Entrance", &"Quarantine"]:
					_check(not _map.is_discovered(room), "%s hidden at start" % room)
				_check(_map.danger(&"Storage") == Danger.UNKNOWN, "undiscovered room has no danger")
				_check(not (_map.links[&"SecurityShelter"] as Array).has(&"Corridor"), "closed door separates shelter and corridor")
				_check(not (_map.links[&"Maintenance"] as Array).has(&"LowerCorridor"), "closed hatch separates maintenance and lower corridor")
				_check(not (_map.links[&"Maintenance"] as Array).has(&"Ventilation"), "maintenance and ventilation stay walled off")
				_check(not (_map.links[&"Ventilation"] as Array).has(&"LowerCorridor"), "ventilation has no way down")
				_check((_map.links[&"LowerCorridor"] as Array).has(&"Entrance"), "lower corridor opens into the entrance")
				_check(not (_map.links[&"Outside"] as Array).has(&"Entrance"), "closed bunker door separates outside and entrance")
				_check(not (_map.links[&"Outside"] as Array).has(&"Quarantine"), "quarantine is sealed from outside")
				_check((_map.links[&"LowerCorridor"] as Array).has(&"Quarantine"), "lower corridor opens into quarantine")
				_check(not (_map.links[&"Entrance"] as Array).has(&"Quarantine"), "entrance and quarantine are walled off")
				_security.interact()
				_storage_door.interact()
				_hatch.interact()
				_entrance.interact()
				_start("doors")
		"doors":
			if _elapsed() == 6:
				_check((_map.links[&"SecurityShelter"] as Array).has(&"Corridor"), "open door links shelter and corridor")
				_check((_map.links[&"Storage"] as Array).has(&"Corridor"), "open door links storage and corridor")
				_check((_map.links[&"Maintenance"] as Array).has(&"LowerCorridor"), "open hatch links maintenance and lower corridor")
				_check((_map.links[&"Outside"] as Array).has(&"Entrance"), "open bunker door links outside and entrance")
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				for target: Vector2 in [Vector2(150, 1050), Vector2(1000, 1050), Vector2(158, 178), Vector2(698, 85), Vector2(130, 640)]:
					var path: PackedVector2Array = _specimen._navigation.path_between(_player.global_position, target, Callable())
					_check(not path.is_empty() and path[-1].distance_to(target) < 30.0, "%s reachable from the outside spawn" % target)
				print("links: ", _map.links)
				_place(_player, Vector2(158, 140))
				_start("shelter")
		"shelter":
			if _elapsed() == 3:
				_check(_map.is_discovered(&"SecurityShelter"), "shelter unlocks on entry")
				_place(_player, Vector2(330, 330))
				_start("walk")
		"walk":
			if _elapsed() == 3:
				_check(_map.is_discovered(&"Corridor"), "corridor unlocks on entry")
				_check(not _map.is_discovered(&"Storage"), "storage still hidden from the corridor")
				_place(_player, Vector2(600, 130))
			elif _elapsed() == 6:
				_check(_map.is_discovered(&"Storage"), "storage unlocks on entry")
				_check(_map.danger(&"Storage") == Danger.YELLOW, "discovered room with no sighting is yellow")
				var before: int = _map.echoes.size()
				_main.get_node("ObjectiveProps/Breaker").interact()
				_check(_map.echoes.size() == before + 1, "breaker noise leaves an echo")
				_check(float(_map.echoes[-1].radius) == 450.0, "echo keeps the true noise radius")
				_place(_player, Vector2(330, 330))
				_place(_specimen, Vector2(560, 120))
				_map._can_detect = func(_target: Node2D) -> bool: return true
				_start("detect")
		"detect":
			if _elapsed() == 10:
				_check(_map.danger(&"Storage") == Danger.RED, "room with a detected creature is red")
				_check(_map.danger(&"Corridor") == Danger.RED_NEAR, "room open to the red room is red-near")
				_storage_door.interact()
				_security.interact()
			elif _elapsed() == 16:
				_check(_map.danger(&"SecurityShelter") == Danger.YELLOW, "shelter behind a closed door stays yellow")
				_map._can_detect = func(_target: Node2D) -> bool: return false
				_check(_map.danger(&"Storage") == Danger.RED, "red holds right after losing sight")
				_start("fade")
		"fade":
			var memory_ticks := int(_map.detection_memory_seconds * Engine.physics_ticks_per_second) + 10
			if _elapsed() == memory_ticks:
				_check(_map.danger(&"Storage") == Danger.YELLOW, "red fades to yellow after the memory window")
				_check(_map.echoes.is_empty(), "echoes fade out")
				var overlay: Node = _main.get_node("MapOverlay")
				var press := InputEventAction.new()
				press.action = "open_map"
				press.pressed = true
				root.push_input(press)
				_check(overlay.full.visible and not overlay.corner.visible, "M opens the full map")
				root.push_input(press)
				_check(not overlay.full.visible and overlay.corner.visible, "M closes the full map")
				_finish()
	return false


func _setup() -> void:
	_player = _main.get_node("Player")
	_specimen = _main.get_node("Specimen01")
	_map = _main.get_node("MapKnowledge")
	_security = _main.get_node("Bunker/SecurityDoor")
	_storage_door = _main.get_node("Bunker/StorageDoor")
	_hatch = _main.get_node("Bunker/MaintenanceHatch")
	_entrance = _main.get_node("Bunker/EntranceDoor")
	_specimen2 = _main.get_node("Specimen02")
	_place(_specimen, Vector2(1000, 640))
	_check(_map.rooms.size() == 10, "ten rooms registered (got %d)" % _map.rooms.size())
	_start("start")


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
