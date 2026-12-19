extends Control
## Draws the player's map knowledge into this control's rect, north-up: discovered rooms tinted by danger, doors,
## the objective marker, the player, and expanding noise echoes. Undiscovered rooms stay black.
## Only the floor the player is on is drawn; the floor name sits in the top-left corner.

const MapKnowledge = preload("res://scripts/map/map_knowledge.gd")

const UNDISCOVERED := Color(0.0, 0.0, 0.0, 0.0)
const FLOOR := Color(0.16, 0.18, 0.18, 0.95)
const YELLOW := Color(0.86, 0.72, 0.22, 0.30)
const RED_NEAR := Color(0.85, 0.30, 0.20, 0.30)
const RED := Color(0.92, 0.18, 0.14, 0.62)
const OUTLINE := Color(0.45, 0.52, 0.52, 0.9)
const DOOR_OPEN := Color(0.40, 0.85, 0.55)
const DOOR_CLOSED := Color(0.85, 0.38, 0.30)
const ECHO := Color(0.75, 0.90, 1.0)
const CREATURE := Color(1.0, 0.36, 0.22)
const OBJECTIVE := Color(0.98, 0.86, 0.35)

var knowledge: MapKnowledge
var player: Node2D
var doors: Array[Node2D] = []
## Callable() -> Variant: Vector2 world position of the current objective, or null.
var objective_position: Callable
var line_scale: float = 1.0
var _world: Rect2
## Floor index (room `floor` meta) currently drawn: the player's floor.
var current_floor: int = 0


func configure(map_knowledge: MapKnowledge, map_player: Node2D, map_doors: Array[Node2D], objective: Callable) -> void:
	knowledge = map_knowledge
	player = map_player
	doors = map_doors
	objective_position = objective
	_show_floor(current_floor)


func _show_floor(floor_index: int) -> void:
	current_floor = floor_index
	_world = Rect2()
	for room_name: StringName in knowledge.rooms:
		if int(knowledge.room_floors.get(room_name, 0)) != floor_index:
			continue
		var room: Rect2 = knowledge.rooms[room_name]
		_world = room if _world.size == Vector2.ZERO else _world.merge(room)


func _on_current_floor(point: Vector2) -> bool:
	return knowledge.floor_at(point) == current_floor


func _process(_delta: float) -> void:
	if knowledge != null and is_instance_valid(player):
		var floor_index := knowledge.floor_at(player.global_position)
		if floor_index != MapKnowledge.NO_FLOOR and floor_index != current_floor:
			_show_floor(floor_index)
	if is_visible_in_tree():
		queue_redraw()


func _to_map(point: Vector2) -> Vector2:
	var fit := _fit()
	return fit.position + (point - _world.position) * fit.size.x / _world.size.x


func _map_scale() -> float:
	return _fit().size.x / _world.size.x


func _fit() -> Rect2:
	if _world.size.x <= 0.0 or _world.size.y <= 0.0:
		return Rect2(Vector2.ZERO, size)
	var ratio := minf(size.x / _world.size.x, size.y / _world.size.y)
	var fitted := _world.size * ratio
	return Rect2((size - fitted) * 0.5, fitted)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.03, 0.82))
	draw_rect(Rect2(Vector2.ZERO, size), OUTLINE, false, 1.0)
	if knowledge == null or _world.size == Vector2.ZERO:
		return
	var map_scale := _map_scale()
	for room_name: StringName in knowledge.rooms:
		if not knowledge.is_discovered(room_name) or int(knowledge.room_floors.get(room_name, 0)) != current_floor:
			continue
		var room: Rect2 = knowledge.rooms[room_name]
		var rect := Rect2(_to_map(room.position), room.size * map_scale)
		draw_rect(rect, FLOOR)
		match knowledge.danger(room_name):
			MapKnowledge.Danger.RED:
				draw_rect(rect, RED)
			MapKnowledge.Danger.RED_NEAR:
				draw_rect(rect, RED_NEAR)
			MapKnowledge.Danger.YELLOW:
				draw_rect(rect, YELLOW)
		draw_rect(rect, OUTLINE, false, line_scale)
	for door in doors:
		if not is_instance_valid(door) or not _near_discovered(door.global_position) or not _on_current_floor(door.global_position):
			continue
		var center := _to_map(door.global_position)
		var half := Vector2(42.0, 3.0) * map_scale + Vector2(1.0, 1.0)
		draw_rect(Rect2(center - half, half * 2.0), DOOR_OPEN if door.is_open else DOOR_CLOSED)
	if objective_position.is_valid():
		var target: Variant = objective_position.call()
		if target is Vector2 and knowledge.is_discovered(knowledge.room_at(target)) and _on_current_floor(target):
			var c := _to_map(target)
			var r := 5.0 * line_scale
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), OBJECTIVE)
	for print_mark: Dictionary in knowledge.footprints:
		if not _on_current_floor(print_mark.origin):
			continue
		var fade := 1.0 - float(print_mark.age) / knowledge.footprint_seconds
		draw_circle(_to_map(print_mark.origin), 2.2 * line_scale, Color(CREATURE, 0.9 * fade))
	for echo: Dictionary in knowledge.echoes:
		if not _on_current_floor(echo.origin):
			continue
		var t := float(echo.age) / knowledge.noise_echo_seconds
		var radius := float(echo.radius) * map_scale * clampf(t * 1.4, 0.05, 1.0)
		var color := Color(CREATURE if echo.get("creature", false) else ECHO, 0.75 * (1.0 - t))
		draw_arc(_to_map(echo.origin), radius, 0.0, TAU, 40, color, line_scale, true)
	draw_string(ThemeDB.fallback_font, Vector2(6.0, 6.0 + 11.0 * line_scale), knowledge.floor_name(current_floor),
		HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * line_scale), OUTLINE)
	if is_instance_valid(player) and _on_current_floor(player.global_position):
		var p := _to_map(player.global_position)
		var light := player.get_node_or_null("Flashlight") as Node2D
		var facing := Vector2.RIGHT.rotated(light.rotation) if light != null else Vector2.UP
		var s := 4.5 * line_scale
		draw_colored_polygon(PackedVector2Array([p + facing * s * 1.6, p + facing.rotated(2.5) * s, p + facing.rotated(-2.5) * s]),
			Color(0.95, 0.95, 0.90))


func _near_discovered(point: Vector2) -> bool:
	for offset in [Vector2(0, -14), Vector2(0, 14), Vector2(-14, 0), Vector2(14, 0)]:
		if knowledge.is_discovered(knowledge.room_at(point + offset)):
			return true
	return false
