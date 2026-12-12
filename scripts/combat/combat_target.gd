extends Node2D

const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")

@export var species_id: StringName
@export var display_name := "Creature"
@export var pick_radius := 16.0
@export var anatomy: Anatomy
@export var presentation: CanvasItem

var reveal_override := false


func can_be_targeted() -> bool:
	return is_inside_tree() and is_visible_in_tree() and is_instance_valid(anatomy) and not anatomy.is_defeated()


func presentation_visible() -> bool:
	return not is_instance_valid(presentation) or presentation.is_visible_in_tree()


func movement_speed() -> float:
	return (get_parent() as CharacterBody2D).velocity.length()
