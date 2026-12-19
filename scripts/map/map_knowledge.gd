extends Node
## What the player knows about the bunker layout: discovered rooms, which rooms connect through open passages,
## where noise rang out, and how dangerous each discovered room looks.
## Danger: RED where the player currently sees a creature or hears its footsteps (held for `detection_memory_seconds`),
## RED_NEAR for rooms that connect freely to a red room, YELLOW for every other discovered room (never certified safe).

signal room_discovered(room_name: StringName)

enum Danger { UNKNOWN, YELLOW, RED_NEAR, RED }

const SOLID := 1 | 16
const EDGE_SAMPLE_STEP := 6.0

## Floor polygons under the bunker root that count as rooms.
@export var room_names: PackedStringArray = PackedStringArray(
	["Outside", "Decontamination", "SecurityOffice", "SupplyStorage", "Laboratory", "UpperHall", "Reception",
	"HiddenRecords", "Elevator", "Observation", "Stairwell", "Generator", "Workshop", "LowerElevator", "Medical",
	"StaffChanging", "LowerHall", "WaterUtility", "Storage", "RestrictedRecords", "LowerStairwell"])
## Display names per floor (the room polygon's `floor` meta: 0 Ground, -1 Level -1).
const FLOOR_NAMES := {0: "GROUND FLOOR", -1: "LEVEL -1"}
## Sentinel for a point outside every room.
const NO_FLOOR := 999
@export_range(0.5, 60.0, 0.5) var detection_memory_seconds: float = 12.0
@export_range(0.05, 1.0, 0.05) var detection_interval: float = 0.1
@export_range(0.1, 5.0, 0.05) var noise_echo_seconds: float = 1.1

## name -> Rect2 in world space, in room_names order.
var rooms: Dictionary = {}
## name -> floor index, from the room polygon's `floor` meta.
var room_floors: Dictionary = {}
var discovered: Dictionary = {}
## name -> Array[StringName] of rooms reachable through an open edge.
var links: Dictionary = {}
## Active echoes: {"origin": Vector2, "radius": float, "age": float, "creature": bool}
var echoes: Array[Dictionary] = []
## Creature footsteps the player heard: {"origin": Vector2, "age": float}
var footprints: Array[Dictionary] = []
@export_range(0.5, 30.0, 0.5) var footprint_seconds: float = 5.0
## Walls and closed doors between the player and a creature step shrink the step's audible radius by this factor.
@export_range(0.0, 1.0, 0.05) var wall_muffling: float = 0.5
## room name -> seconds left at RED.
var _red: Dictionary = {}
var _player: Node2D
var _can_detect: Callable
var _until_detection: float = 0.0
var _links_dirty_ticks: int = 0


## `can_detect` is Callable(target: Node2D) -> bool: whether the player currently perceives that creature.
func configure(bunker: Node2D, player: Node2D, can_detect: Callable) -> void:
	_player = player
	_can_detect = can_detect
	for room_name in room_names:
		var polygon := bunker.get_node_or_null(NodePath(room_name)) as Polygon2D
		if polygon == null:
			continue
		var bounds := Rect2(polygon.polygon[0], Vector2.ZERO)
		for vertex in polygon.polygon:
			bounds = bounds.expand(vertex)
		rooms[StringName(room_name)] = Rect2(polygon.to_global(bounds.position), bounds.size * polygon.global_scale)
		room_floors[StringName(room_name)] = int(polygon.get_meta("floor", 0))
	mark_links_dirty()


func room_at(point: Vector2) -> StringName:
	for room_name: StringName in rooms:
		if (rooms[room_name] as Rect2).grow(0.5).has_point(point):
			return room_name
	return &""


## Floor of the room containing `point`, or NO_FLOOR outside every room.
func floor_at(point: Vector2) -> int:
	var room_name := room_at(point)
	return NO_FLOOR if room_name.is_empty() else int(room_floors.get(room_name, 0))


func floor_name(floor_index: int) -> String:
	return FLOOR_NAMES.get(floor_index, "")


func is_discovered(room_name: StringName) -> bool:
	return discovered.has(room_name)


func danger(room_name: StringName) -> Danger:
	if not is_discovered(room_name):
		return Danger.UNKNOWN
	if _red.has(room_name):
		return Danger.RED
	for other: StringName in links.get(room_name, []):
		if _red.has(other):
			return Danger.RED_NEAR
	return Danger.YELLOW


func add_noise(origin: Vector2, radius: float) -> void:
	# Footsteps arrive every few frames; fold a repeat into the fresh ring instead of stacking rings.
	for echo: Dictionary in echoes:
		if not echo.get("creature", false) and float(echo.age) < 0.3 and (echo.origin as Vector2).distance_to(origin) < 24.0 and float(echo.radius) >= radius:
			return
	echoes.append({"origin": origin, "radius": radius, "age": 0.0, "creature": false})


## A creature footstep. Recorded only when the player is within earshot, which also marks its room red.
## Returns whether the player heard it.
func add_creature_step(origin: Vector2, radius: float) -> bool:
	if not is_instance_valid(_player):
		return false
	var audible := radius
	var query := PhysicsRayQueryParameters2D.create(_player.global_position, origin, 1)
	if not _player.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		audible *= wall_muffling
	if _player.global_position.distance_to(origin) > audible:
		return false
	echoes.append({"origin": origin, "radius": radius * 0.35, "age": 0.0, "creature": true})
	footprints.append({"origin": origin, "age": 0.0})
	var room_name := room_at(origin)
	if not room_name.is_empty():
		_red[room_name] = detection_memory_seconds
	return true


## Door state changed; physics needs a tick to apply the blocker's deferred disable.
func mark_links_dirty() -> void:
	_links_dirty_ticks = 2


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or rooms.is_empty():
		return
	if _links_dirty_ticks > 0:
		_links_dirty_ticks -= 1
		if _links_dirty_ticks == 0:
			_rebuild_links()
	var here := room_at(_player.global_position)
	if not here.is_empty() and not discovered.has(here):
		discovered[here] = true
		room_discovered.emit(here)
	for index in range(echoes.size() - 1, -1, -1):
		echoes[index].age = float(echoes[index].age) + delta
		if float(echoes[index].age) >= noise_echo_seconds:
			echoes.remove_at(index)
	for index in range(footprints.size() - 1, -1, -1):
		footprints[index].age = float(footprints[index].age) + delta
		if float(footprints[index].age) >= footprint_seconds:
			footprints.remove_at(index)
	for room_name: StringName in _red.keys():
		_red[room_name] = float(_red[room_name]) - delta
		if float(_red[room_name]) <= 0.0:
			_red.erase(room_name)
	_until_detection -= delta
	if _until_detection <= 0.0:
		_until_detection = detection_interval
		_detect()


func _detect() -> void:
	if not _can_detect.is_valid():
		return
	for item in get_tree().get_nodes_in_group("combat_targets"):
		var target := item as Node2D
		if target == null or not bool(_can_detect.call(target)):
			continue
		var room_name := room_at(target.global_position)
		if not room_name.is_empty():
			_red[room_name] = detection_memory_seconds


func _rebuild_links() -> void:
	links.clear()
	var names: Array = rooms.keys()
	for room_name in names:
		links[room_name] = []
	var space := _player.get_world_2d().direct_space_state
	for i in range(names.size()):
		for j in range(i + 1, names.size()):
			if _edge_open(space, rooms[names[i]], rooms[names[j]]):
				(links[names[i]] as Array).append(names[j])
				(links[names[j]] as Array).append(names[i])


func _edge_open(space: PhysicsDirectSpaceState2D, a: Rect2, b: Rect2) -> bool:
	var samples := PackedVector2Array()
	if is_equal_approx(a.end.y, b.position.y) or is_equal_approx(b.end.y, a.position.y):
		var y := a.end.y if is_equal_approx(a.end.y, b.position.y) else a.position.y
		var x := maxf(a.position.x, b.position.x) + EDGE_SAMPLE_STEP
		while x < minf(a.end.x, b.end.x) - EDGE_SAMPLE_STEP:
			samples.append(Vector2(x, y))
			x += EDGE_SAMPLE_STEP
	elif is_equal_approx(a.end.x, b.position.x) or is_equal_approx(b.end.x, a.position.x):
		var x := a.end.x if is_equal_approx(a.end.x, b.position.x) else a.position.x
		var y := maxf(a.position.y, b.position.y) + EDGE_SAMPLE_STEP
		while y < minf(a.end.y, b.end.y) - EDGE_SAMPLE_STEP:
			samples.append(Vector2(x, y))
			y += EDGE_SAMPLE_STEP
	for point in samples:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = point
		query.collision_mask = SOLID
		if space.intersect_point(query, 1).is_empty():
			return true
	return false
