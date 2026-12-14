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
var _generator_door: Node
var _entrance: Node
var _specimen2: CharacterBody2D
var _failures: int = 0
var _tick: int = 0
var _phase: String = "setup"
var _phase_start: int = 0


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
		_place(_specimen2, Vector2(840, 1800))
		_specimen2.begin_strike_recovery()
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"start":
			if _elapsed() == 4:
				_check(_map.is_discovered(&"Outside"), "outside discovered at spawn")
				for room: String in _map.room_names:
					if room != "Outside":
						_check(not _map.is_discovered(StringName(room)), "%s hidden at start" % room)
				_check(_map.danger(&"SupplyStorage") == Danger.UNKNOWN, "undiscovered room has no danger")
				_check(not _linked(&"SecurityOffice", &"UpperHall"), "closed door and glass separate the office and the hall")
				_check(not _linked(&"Outside", &"Decontamination"), "closed bunker door separates the yard and decontamination")
				_check(_linked(&"Decontamination", &"UpperHall"), "decontamination opens onto the upper hall")
				_check(_linked(&"Laboratory", &"UpperHall"), "laboratory opens onto the upper hall")
				_check(_linked(&"Reception", &"UpperHall"), "reception opens onto the upper hall")
				_check(_linked(&"Stairwell", &"UpperHall") and _linked(&"Elevator", &"UpperHall"), "ground stairs and elevator open onto the upper hall")
				_check(_linked(&"LowerStairwell", &"LowerHall") and _linked(&"LowerElevator", &"LowerHall"), "lower stairs and elevator open onto the lower hall")
				_check(not _linked(&"Stairwell", &"LowerStairwell") and not _linked(&"Elevator", &"LowerElevator"), "floors are not physically connected")
				_check(_map.room_floors[&"Generator"] == -1 and _map.room_floors[&"Laboratory"] == 0, "rooms know their floor")
				_check(not _linked(&"Generator", &"LowerHall"), "closed door separates the generator room")
				_check(not _linked(&"Reception", &"Observation"), "reception and observation are walled off")
				_check(not _linked(&"Observation", &"Medical"), "observation and medical are walled off")
				_check(_linked(&"StaffChanging", &"LowerHall"), "staff changing opens onto the lower hall")
				_security.interact()
				_storage_door.interact()
				_generator_door.interact()
				_entrance.interact()
				_start("doors")
		"doors":
			if _elapsed() == 6:
				_check(_linked(&"SecurityOffice", &"UpperHall"), "open door links the office and the hall")
				_check(_linked(&"SupplyStorage", &"UpperHall"), "open door links supply storage and the hall")
				_check(_linked(&"Generator", &"LowerHall"), "open door links the generator room and the lower hall")
				_check(_linked(&"Outside", &"Decontamination"), "open bunker door links the yard and decontamination")
				_specimen._navigation.rebuild(_specimen._bunker, _specimen._walls, _specimen._doors)
				var lower_arrival: Vector2 = _main.get_node("Bunker/ElevatorUp").arrival_point()
				for target: Vector2 in [Vector2(180, 320), Vector2(1150, 290), Vector2(660, 630), Vector2(60, 600), Vector2(800, 40)]:
					var path: PackedVector2Array = _specimen._navigation.path_between(_player.global_position, target, Callable())
					_check(not path.is_empty() and path[-1].distance_to(target) < 30.0, "%s reachable from the outside spawn" % target)
				for target: Vector2 in [Vector2(240, 1780), Vector2(1080, 1800), Vector2(200, 1440), Vector2(60, 1500)]:
					var path: PackedVector2Array = _specimen._navigation.path_between(lower_arrival, target, Callable())
					_check(not path.is_empty() and path[-1].distance_to(target) < 30.0, "%s reachable from the lower elevator" % target)
				var across: PackedVector2Array = _specimen._navigation.path_between(_player.global_position, Vector2(240, 1780), Callable())
				_check(across.is_empty() or across[-1].distance_to(Vector2(240, 1780)) > 100.0, "no walkable path between floors")
				print("links: ", _map.links)
				_place(_player, Vector2(180, 320))
				_start("shelter")
		"shelter":
			if _elapsed() == 3:
				_check(_map.is_discovered(&"SecurityOffice"), "shelter office unlocks on entry")
				_place(_player, Vector2(400, 460))
				_start("walk")
		"walk":
			if _elapsed() == 3:
				_check(_map.is_discovered(&"UpperHall"), "hall unlocks on entry")
				_check(not _map.is_discovered(&"SupplyStorage"), "supply storage still hidden from the hall")
				_place(_player, Vector2(480, 320))
			elif _elapsed() == 6:
				_check(_map.is_discovered(&"SupplyStorage"), "supply storage unlocks on entry")
				_check(_map.danger(&"SupplyStorage") == Danger.YELLOW, "discovered room with no sighting is yellow")
				var before: int = _map.echoes.size()
				_main.get_node("ObjectiveProps/Breaker").interact()
				_check(_map.echoes.size() == before + 1, "breaker noise leaves an echo")
				_check(float(_map.echoes[-1].radius) == 450.0, "echo keeps the true noise radius")
				_place(_player, Vector2(400, 460))
				_place(_specimen, Vector2(480, 300))
				_map._can_detect = func(_target: Node2D) -> bool: return true
				_start("detect")
		"detect":
			if _elapsed() == 10:
				_check(_map.danger(&"SupplyStorage") == Danger.RED, "room with a detected creature is red")
				_check(_map.danger(&"UpperHall") == Danger.RED_NEAR, "room open to the red room is red-near")
				_storage_door.interact()
				_security.interact()
			elif _elapsed() == 16:
				_check(_map.danger(&"SecurityOffice") == Danger.YELLOW, "shelter behind a closed door stays yellow")
				_map._can_detect = func(_target: Node2D) -> bool: return false
				_check(_map.danger(&"SupplyStorage") == Danger.RED, "red holds right after losing sight")
				_start("fade")
		"fade":
			var memory_ticks := int(_map.detection_memory_seconds * Engine.physics_ticks_per_second) + 10
			if _elapsed() == memory_ticks:
				_check(_map.danger(&"SupplyStorage") == Danger.YELLOW, "red fades to yellow after the memory window")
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
	_storage_door = _main.get_node("Bunker/SupplyDoor")
	_generator_door = _main.get_node("Bunker/GeneratorDoor")
	_entrance = _main.get_node("Bunker/EntranceDoor")
	_specimen2 = _main.get_node("Specimen02")
	_place(_specimen, Vector2(1100, 640))
	_check(_map.rooms.size() == 21, "21 rooms registered (got %d)" % _map.rooms.size())
	_start("start")


func _linked(a: StringName, b: StringName) -> bool:
	return (_map.links.get(a, []) as Array).has(b)


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
