extends Node
## Child-node state machine: every direct child State is a behaviour of `actor`. The actor calls `start()` once
## it is configured. Only the current state runs. States switch by emitting `transition_requested`; the actor can
## force a change with `transition_to()` (for example a stun from outside).

const State = preload("res://scripts/core/state_machine/state.gd")

signal state_changed(state_name: StringName)

@export var initial_state: StringName

var current: State
var states: Dictionary = {}


func start(actor: Node, msg: Dictionary = {}) -> void:
	for child in get_children():
		if child is State:
			var state := child as State
			states[StringName(state.name)] = state
			state.actor = actor
			if not state.transition_requested.is_connected(transition_to):
				state.transition_requested.connect(transition_to)
	transition_to(initial_state, msg)


func current_name() -> StringName:
	return StringName(current.name) if current != null else &""


func transition_to(next_state: StringName, msg: Dictionary = {}) -> void:
	var next: State = states.get(next_state)
	if next == null:
		push_error("%s: unknown state %s" % [get_parent().name, next_state])
		return
	if current != null:
		current.exit()
	current = next
	current.enter(msg)
	state_changed.emit(next_state)


func _process(delta: float) -> void:
	if current != null:
		current.update(delta)


func _physics_process(delta: float) -> void:
	if current != null:
		current.physics_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if current != null:
		current.handle_input(event)
