extends RefCounted
## Shared stimulus bus: "something happened at `position`, perceivable within `strength` px". Emitters call
## `StimulusBus.emit_stimulus(...)`; perceivers call `StimulusBus.listen(callable)` once and filter by type and
## distance themselves. It is a static, process-wide bus (no autoload), so test rooms and headless tests get it too.
## Listener signature: func(type: StringName, position: Vector2, strength: float, source: Node) -> void
## A listener's connection drops automatically when its object is freed.

signal stimulus(type: StringName, position: Vector2, strength: float, source: Node)

## Audible events: footsteps, doors, objective props, dashes, impacts. Strength is the audible radius in px.
const SOUND := &"sound"
## Visible light the player carries (light aura). Strength is the visible radius in px; perceivers need a clear line.
const LIGHT := &"light"

## Walls, glass (16) and closed doors or barricades (1). Bodies of creatures and the player are not obstacles.
const OBSTACLE_MASK := 1 | 16
## Safety cap on obstacles walked along one line.
const MAX_OBSTACLES := 12

static var _shared: RefCounted
static var muffling: Resource = load("res://resources/core/stimulus_muffling.tres")


static func _bus() -> RefCounted:
	if _shared == null:
		_shared = (load("res://scripts/core/stimulus_bus.gd") as GDScript).new()
	return _shared


static func emit_stimulus(type: StringName, position: Vector2, strength: float, source: Node) -> void:
	_bus().emit_signal("stimulus", type, position, strength, source)


static func listen(callable: Callable) -> void:
	if not _bus().is_connected("stimulus", callable):
		_bus().connect("stimulus", callable)


static func unlisten(callable: Callable) -> void:
	if _bus().is_connected("stimulus", callable):
		_bus().disconnect("stimulus", callable)


## Strength (radius in px) of a stimulus as perceived at `listener`: the emitted strength weakened by every closed
## door and wall on the straight line from `origin` (see stimulus_muffling.tres). Returns 0 when more than
## `max_walls` walls are in the way. Every listener applies this before its own range check.
static func perceived_strength(space: PhysicsDirectSpaceState2D, origin: Vector2, listener: Vector2, strength: float,
		exclude: Array[RID] = []) -> float:
	var offset := listener - origin
	if offset.length_squared() < 1.0:
		return strength
	var direction := offset.normalized()
	var perceived := strength
	var walls := 0
	var from := origin
	for i in MAX_OBSTACLES:
		var query := PhysicsRayQueryParameters2D.create(from, listener, OBSTACLE_MASK, exclude)
		# A ray that starts inside a shape ignores it, so stepping just past each entry point moves on to the next
		# obstacle without counting the same one twice.
		query.hit_from_inside = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		if _is_door(hit.collider as Node):
			perceived *= float(muffling.get("closed_door_multiplier"))
		else:
			walls += 1
			if walls > int(muffling.get("max_walls")):
				return 0.0
			perceived *= float(muffling.get("wall_multiplier"))
		from = (hit.position as Vector2) + direction
		if (listener - from).dot(direction) <= 0.0:
			break
	return perceived


## Door blockers (a door's Blocker body) and barricades count as doors; everything else on the mask is a wall.
static func _is_door(collider: Node) -> bool:
	if collider == null:
		return false
	if collider.has_method("take_dash_hit"):
		return true
	var parent := collider.get_parent()
	return parent != null and parent.has_signal("bulkhead_changed")

