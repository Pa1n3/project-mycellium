extends Area2D
## Escape tunnel gate in the yard. Needs the cure research and keycard (`unlocked`). Unlocking it is loud and starts
## a countdown; when the gate opens, stepping into the tunnel emits `boarded`. (Script kept as exit_lift: the
## objective chain still speaks of call / arrive / board.)

signal called
signal arrived
signal boarded
signal noise_emitted(origin: Vector2, radius: float)

enum LiftState { IDLE, CALLED, ARRIVED, BOARDED }

@export_range(0.5, 60.0, 0.5) var arrival_seconds: float = 8.0
@export var call_noise_radius: float = 600.0
@export var arrival_noise_radius: float = 420.0

var unlocked: bool = false
var lift_state: LiftState = LiftState.IDLE
var arriving_in: float = 0.0

@onready var _doors: Polygon2D = $Doors
@onready var _cabin: Area2D = $Cabin


func _ready() -> void:
	_cabin.body_entered.connect(_on_cabin_body_entered)


func set_unlocked(on: bool) -> void:
	unlocked = on


func get_interaction_prompt() -> String:
	match lift_state:
		LiftState.IDLE:
			return "[E] Unlock the tunnel gate" if unlocked else "Tunnel gate locked: needs the cure research and a keycard"
		LiftState.CALLED:
			return "Gate opening in %ds" % ceili(arriving_in)
	return ""


func interact() -> void:
	if lift_state != LiftState.IDLE or not unlocked:
		return
	lift_state = LiftState.CALLED
	arriving_in = arrival_seconds
	noise_emitted.emit(global_position, call_noise_radius)
	called.emit()


func _physics_process(delta: float) -> void:
	if lift_state != LiftState.CALLED:
		return
	arriving_in = maxf(0.0, arriving_in - delta)
	if arriving_in > 0.0:
		return
	lift_state = LiftState.ARRIVED
	_doors.hide()
	noise_emitted.emit(global_position, arrival_noise_radius)
	arrived.emit()
	for body in _cabin.get_overlapping_bodies():
		_on_cabin_body_entered(body)


func _on_cabin_body_entered(body: Node2D) -> void:
	if lift_state == LiftState.ARRIVED and body.is_in_group("player"):
		lift_state = LiftState.BOARDED
		boarded.emit()
