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

static var _shared: RefCounted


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
