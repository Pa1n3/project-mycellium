extends StaticBody2D
## Breakable plank barricade across a doorway. Blocks bodies and navigation (group `nav_obstacles`), not light.
## Heavy impacts (a Lunger dash) call `take_dash_hit()`; after `hits_to_break` it collapses with a loud crash.
## Bulkheads are not barricades: nothing breaks them ("welded").

const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")
const WorldUnits = preload("res://scripts/core/world_units.gd")

signal damaged(hits_left: int)
signal broken(origin: Vector2)

@export_range(1, 10, 1) var hits_to_break: int = 2
@export_range(0.0, 30.0, 0.5) var break_noise_tiles: float = 12.0

var hits_left: int = 0

@onready var _collision: CollisionShape2D = $Collision
@onready var _planks: Node2D = $Planks
@onready var _splinters: Node2D = $Splinters


func _ready() -> void:
	hits_left = hits_to_break
	add_to_group("nav_obstacles")
	_splinters.hide()


func is_blocking() -> bool:
	return hits_left > 0


## The rectangle navigation must treat as solid while the barricade stands.
func blocker_shape() -> CollisionShape2D:
	return _collision


## Returns true when this hit broke it.
func take_dash_hit() -> bool:
	if hits_left <= 0:
		return false
	hits_left -= 1
	damaged.emit(hits_left)
	if hits_left > 0:
		_planks.rotation = deg_to_rad(4.0 * (hits_to_break - hits_left))
		return false
	_collision.set_deferred("disabled", true)
	_planks.hide()
	_splinters.show()
	StimulusBus.emit_stimulus(StimulusBus.SOUND, global_position, WorldUnits.tiles(break_noise_tiles), self)
	broken.emit(global_position)
	return true
