extends Node
## One behaviour of an actor's child-node StateMachine. States never free the actor or touch sibling states;
## they ask for a change with `transition_requested`.

signal transition_requested(next_state: StringName, msg: Dictionary)

## The entity this state drives; set by the StateMachine before the first `enter`.
var actor: Node


func enter(_msg: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass


func request(next_state: StringName, msg: Dictionary = {}) -> void:
	transition_requested.emit(next_state, msg)
