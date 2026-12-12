extends Node2D

const PauseMenu = preload("res://scripts/ui/pause_menu.gd")

var _game_over := false
var _debug_enabled := false
var _reveal_bunker := false
var _state_history := PackedStringArray(["PATROL"])

@onready var _ambient: CanvasModulate = $Ambient
@onready var _player: CharacterBody2D = $Player
@onready var _specimen = $Specimen01
@onready var _bunker: Node2D = $Bunker
@onready var _failure: Control = $EncounterHUD/Failure
@onready var _survival = $Survival
@onready var _debug_status: Label = $EncounterHUD/PredatorDebug


func _ready() -> void:
	# First child: unhandled Esc reaches it only after the rest menu, sleep summary and combat lock decline it.
	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	move_child(pause_menu, 0)
	var doors: Array[Node] = []
	for child in _bunker.get_children():
		if child.has_signal("bulkhead_changed"):
			doors.append(child)
			child.connect("bulkhead_changed", _on_bulkhead_changed)
	var patrol: Array[Vector2] = []
	for marker in $Patrol.get_children():
		patrol.append(marker.global_position)
	_specimen.configure(_player, _bunker, _bunker.get_node("Walls"), doors, patrol,
		func() -> float: return _survival.elapsed_minutes)
	_player.connect("noise_emitted", _specimen.hear_noise)
	_specimen.caught.connect(_on_caught)
	_specimen.struck_player.connect(_on_specimen_struck)
	_specimen.state_changed.connect(_on_predator_state_changed)
	_update_debug_status()
	_survival.configure(_player, _specimen, $ShelterEvidence, $Bunker/SecurityDoor)
	$ShelterBed.rest_requested.connect(_survival.open_menu)
	_player.combat.configure(self)
	for pickup in get_tree().get_nodes_in_group("item_pickups"):
		pickup.connect("collect_requested", _on_pickup_requested)
	_player.combat.condition.configure(
		func() -> float: return _survival.fatigue,
		func() -> float: return _survival.elapsed_minutes,
		_survival.is_resting, _specimen.threatens_player)


func _on_predator_state_changed(state_name: String) -> void:
	_state_history.append(state_name)
	if _state_history.size() > 5:
		_state_history.remove_at(0)
	_update_debug_status()


func _update_debug_status() -> void:
	var memory := _format_vector(_specimen.last_known_position) if _specimen.has_last_known else "—"
	_debug_status.text = "SPECIMEN 01   %s   %s\n%s\nPhysical %s   Logical %s\nTarget %s   Last seen %s   Velocity %s\nSleep events: %s\n%s" % [
		_state_history[-1], "ABSTRACT" if _specimen.sleep_simulating else "REAL-TIME",
		" → ".join(_state_history), _format_vector(_specimen.global_position),
		_format_vector(_specimen.logical_position()), _format_vector(_specimen.destination),
		memory, _format_vector(_specimen.velocity), _survival.recent_sleep_events(), _specimen.memory_debug_summary()]
	_debug_status.text += "\n%s\nImpairments %s" % [_player.combat.debug_summary(), _specimen.combat_impairments()]



func _process(_delta: float) -> void:
	if _debug_enabled:
		_update_debug_status()


func _format_vector(vector: Vector2) -> String:
	return "(%.1f, %.1f)" % [vector.x, vector.y]


func _on_bulkhead_changed(origin: Vector2, radius: float) -> void:
	_specimen.navigation_changed()
	_specimen.hear_noise(origin, radius)


func _on_pickup_requested(pickup: Area2D) -> void:
	var leftover: int = _player.inventory.add(pickup.item, pickup.count)
	if leftover == pickup.count:
		_player.inventory_panel.show_feedback("Bag full")
		_player.inventory_panel.show()
		return
	pickup.set_remaining(leftover)


func _on_specimen_struck() -> void:
	if _game_over or not _player.health.take_hit():
		return
	if _player.health.is_dead():
		_specimen.confirm_catch()
	else:
		_specimen.begin_strike_recovery()


func _on_caught() -> void:
	if _game_over:
		return
	_game_over = true
	_survival.stop_for_encounter()
	_player.set_controls_locked(true)
	_failure.show()
	_player.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	_specimen.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)


func _unhandled_input(event: InputEvent) -> void:
	if _game_over and event.is_action_pressed("restart_encounter"):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()
	elif event.is_action_pressed("reveal_bunker"):
		_reveal_bunker = not _reveal_bunker
		_ambient.visible = not _reveal_bunker
		_specimen.set_reveal_override(_reveal_bunker)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("predator_debug"):
		_debug_enabled = not _debug_enabled
		_specimen.set_debug_enabled(_debug_enabled)
		_debug_status.visible = _debug_enabled
		get_viewport().set_input_as_handled()
