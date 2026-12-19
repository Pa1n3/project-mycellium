extends RefCounted

const CELL_SIZE := 12.0
const CLEARANCE := 15.0

var _grid := AStarGrid2D.new()
var _bunker: Node2D


func rebuild(bunker: Node2D, walls: Node2D, doors: Array[Node]) -> void:
	_bunker = bunker
	var boundary := Rect2()
	var first := true
	for room in bunker.get_children():
		if room is Polygon2D and not room.name.begins_with("Growth"):
			var bounds := _bounds(room, room.polygon)
			boundary = bounds if first else boundary.merge(bounds)
			first = false
	_grid.region = Rect2i(Vector2i((boundary.position / CELL_SIZE).floor()),
		Vector2i((boundary.size / CELL_SIZE).ceil()))
	_grid.cell_size = Vector2.ONE * CELL_SIZE
	_grid.offset = Vector2.ONE * CELL_SIZE * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region, false)
	for wall in walls.find_children("*", "CollisionPolygon2D", true, false):
		if wall is CollisionPolygon2D and not wall.disabled:
			_block(_bounds(wall, wall.polygon))
	for door in doors:
		if door.is_open:
			continue
		var collider: CollisionShape2D = door.get_node("Blocker/Collision")
		var half := (collider.shape as RectangleShape2D).size * 0.5
		_block(_bounds(collider, PackedVector2Array([-half, Vector2(half.x, -half.y),
			half, Vector2(-half.x, half.y)])))
	# Other standing obstacles, such as barricades, that are not part of the wall body.
	for obstacle in bunker.get_tree().get_nodes_in_group("nav_obstacles"):
		if not obstacle.has_method("is_blocking") or not obstacle.call("is_blocking"):
			continue
		var shape := obstacle.call("blocker_shape") as CollisionShape2D
		var rect := shape.shape as RectangleShape2D
		if rect == null:
			continue
		var extent := rect.size * 0.5
		_block(_bounds(shape, PackedVector2Array([-extent, Vector2(extent.x, -extent.y),
			extent, Vector2(-extent.x, extent.y)])))


func path_between(start: Vector2, destination: Vector2, can_enter: Callable) -> PackedVector2Array:
	var from := _nearest_open(_bunker.to_local(start), can_enter)
	var to := _nearest_open(_bunker.to_local(destination))
	if not _grid.region.has_point(from) or not _grid.region.has_point(to):
		return PackedVector2Array()
	var path := _grid.get_point_path(from, to, true)
	for index in range(path.size()):
		path[index] = _bunker.to_global(path[index])
	return path


func _nearest_open(point: Vector2, can_enter := Callable()) -> Vector2i:
	var cell := Vector2i((point / CELL_SIZE).floor())
	var nearest := _grid.region.end
	var distance := INF
	for x in range(cell.x - 3, cell.x + 4):
		for y in range(cell.y - 3, cell.y + 4):
			var candidate := Vector2i(x, y)
			if not _grid.region.has_point(candidate) or _grid.is_point_solid(candidate):
				continue
			var candidate_distance := point.distance_squared_to(_grid.get_point_position(candidate))
			if candidate_distance < distance and (not can_enter.is_valid() \
				or can_enter.call(_bunker.to_global(_grid.get_point_position(candidate)))):
				distance = candidate_distance
				nearest = candidate
	return nearest


func _bounds(node: Node2D, vertices: PackedVector2Array) -> Rect2:
	var bounds := Rect2(_bunker.to_local(node.to_global(vertices[0])), Vector2.ZERO)
	for vertex in vertices:
		bounds = bounds.expand(_bunker.to_local(node.to_global(vertex)))
	return bounds


func _block(rect: Rect2) -> void:
	var bounds := rect.grow(CLEARANCE)
	var first := Vector2i((bounds.position / CELL_SIZE).floor())
	var last := Vector2i((bounds.end / CELL_SIZE).ceil())
	var cells := Rect2i(first, last - first).intersection(_grid.region)
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			var cell := Vector2i(x, y)
			if bounds.has_point(_grid.get_point_position(cell)):
				_grid.set_point_solid(cell)
