extends Node2D

const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const ObjectiveTracker = preload("res://scripts/main/objective_tracker.gd")
const EndScreen = preload("res://scripts/ui/end_screen.gd")
const MapKnowledge = preload("res://scripts/map/map_knowledge.gd")
const MapOverlay = preload("res://scripts/map/map_overlay.gd")
const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")

var map_knowledge: MapKnowledge
var map_overlay: MapOverlay
var objectives: ObjectiveTracker
var end_screen: EndScreen
var _pause_menu: PauseMenu
var _game_over := false
var _run_start_msec: int = 0
var _hits_taken: int = 0
var _items_used: int = 0
var _debug_enabled := false
var _reveal_bunker := false
var _state_history := PackedStringArray(["PATROL"])
var _transferring := false
var _transfer_fade: ColorRect
## Seconds for each half of the floor-change fade (out, then in).
const TRANSFER_FADE_SECONDS := 0.35

@onready var _ambient: CanvasModulate = $Ambient
@onready var _player: CharacterBody2D = $Player
## Predator node name -> its patrol marker parent. Specimen 01 is the primary one (debug panel, sleep simulation).
const PREDATOR_PATROLS := {"Specimen01": "Patrol", "Specimen02": "PatrolLower"}

var predators: Array[CharacterBody2D] = []

@onready var _specimen = $Specimen01
@onready var _bunker: Node2D = $Bunker
@onready var _survival = $Survival
@onready var _debug_status: Label = $EncounterHUD/PredatorDebug


func _ready() -> void:
	# First child: unhandled Esc reaches it only after the rest menu, sleep summary and combat lock decline it.
	_pause_menu = PauseMenu.new()
	_pause_menu.name = "PauseMenu"
	add_child(_pause_menu)
	move_child(_pause_menu, 0)
	_run_start_msec = Time.get_ticks_msec()
	objectives = ObjectiveTracker.new()
	objectives.name = "ObjectiveTracker"
	add_child(objectives)
	var props := $ObjectiveProps
	objectives.configure(props.get_node("Breaker"), props.get_node("CureTerminal"), props.get_node("ExitLift"))
	objectives.run_won.connect(_on_run_won)
	for prop in props.get_children():
		prop.connect("noise_emitted", _on_objective_noise)
	_pause_menu.objective_provider = objectives.objective_text
	end_screen = EndScreen.new()
	end_screen.name = "EndScreen"
	add_child(end_screen)
	var doors: Array[Node] = []
	for child in _bunker.get_children():
		if child.has_signal("bulkhead_changed"):
			doors.append(child)
			child.connect("bulkhead_changed", _on_bulkhead_changed)
		elif child.has_signal("transfer_requested"):
			child.connect("transfer_requested", _on_transfer_requested)
	_build_transfer_fade()
	for predator_name: String in PREDATOR_PATROLS:
		var predator := get_node_or_null(predator_name) as CharacterBody2D
		if predator == null:
			continue
		var patrol: Array[Vector2] = []
		for marker in get_node(PREDATOR_PATROLS[predator_name]).get_children():
			patrol.append(marker.global_position)
		predator.configure(_player, _bunker, _bunker.get_node("Walls"), doors, patrol,
			func() -> float: return _survival.elapsed_minutes)
		predator.caught.connect(_on_caught)
		predator.struck_player.connect(_on_specimen_struck.bind(predator))
		predators.append(predator)
	_specimen.state_changed.connect(_on_predator_state_changed)
	_update_debug_status()
	_survival.configure(_player, _specimen, $ShelterEvidence, $Bunker/SecurityDoor)
	$ShelterBed.rest_requested.connect(_survival.open_menu)
	_player.combat.configure(self)
	for pickup in get_tree().get_nodes_in_group("item_pickups"):
		pickup.connect("collect_requested", _on_pickup_requested)
	_player.connect("noise_emitted", _on_player_noise)
	_build_map(doors)
	_player.health.damaged.connect(_on_player_damaged)
	_player.inventory.item_used.connect(func(_item: Resource) -> void: _items_used += 1)
	_player.combat.condition.configure(
		func() -> float: return _survival.fatigue,
		func() -> float: return _survival.elapsed_minutes,
		_survival.is_resting, _any_predator_threatens)


func _any_predator_threatens() -> bool:
	for predator in predators:
		if predator.threatens_player():
			return true
	return false


## Only Specimen 01 has an abstract sleep simulation; the others hold still while the player rests.
func _physics_process(_delta: float) -> void:
	var resting: bool = _survival.is_resting()
	for predator in predators:
		if predator != _specimen and not _game_over:
			predator.process_mode = Node.PROCESS_MODE_DISABLED if resting else Node.PROCESS_MODE_INHERIT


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
	map_knowledge.mark_links_dirty()
	map_knowledge.add_noise(origin, radius)
	for predator in predators:
		predator.navigation_changed()
	StimulusBus.emit_stimulus(StimulusBus.SOUND, origin, radius, null)


func _build_transfer_fade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TransferFade"
	layer.layer = 9
	add_child(layer)
	_transfer_fade = ColorRect.new()
	_transfer_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transfer_fade.color = Color(0, 0, 0, 0)
	layer.add_child(_transfer_fade)
	_transfer_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func is_transferring() -> bool:
	return _transferring


## Elevator or stairs: fade out, move the player to the other floor, fade in. Predators stay on their own floor.
func _on_transfer_requested(arrival: Vector2) -> void:
	if _transferring or _game_over:
		return
	_transferring = true
	_player.set_controls_locked(true)
	var tween := create_tween()
	tween.tween_property(_transfer_fade, "color:a", 1.0, TRANSFER_FADE_SECONDS)
	tween.tween_callback(_place_player_after_transfer.bind(arrival))
	tween.tween_interval(0.2)
	tween.tween_property(_transfer_fade, "color:a", 0.0, TRANSFER_FADE_SECONDS)
	tween.tween_callback(_finish_transfer)


func _place_player_after_transfer(arrival: Vector2) -> void:
	_player.global_position = arrival
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()


func _finish_transfer() -> void:
	_transferring = false
	if not _game_over:
		_player.set_controls_locked(false)


func _on_pickup_requested(pickup: Area2D) -> void:
	if pickup.item.weapon != null:
		_player.combat.equip(pickup.item.weapon)
		pickup.set_remaining(0)
		return
	var leftover: int = _player.inventory.add(pickup.item, pickup.count)
	if leftover == pickup.count:
		_player.inventory_panel.show_feedback("Bag full")
		_player.inventory_panel.show()
		return
	pickup.set_remaining(leftover)


func _build_map(doors: Array[Node]) -> void:
	map_knowledge = MapKnowledge.new()
	map_knowledge.name = "MapKnowledge"
	add_child(map_knowledge)
	map_knowledge.configure(_bunker, _player, _player.combat.can_perceive)
	var door_nodes: Array[Node2D] = []
	for door in doors:
		door_nodes.append(door as Node2D)
	map_overlay = MapOverlay.new()
	map_overlay.name = "MapOverlay"
	add_child(map_overlay)
	map_overlay.configure(map_knowledge, _player, door_nodes, objectives.objective_position)
	_player.connect("noise_emitted", map_knowledge.add_noise)
	for predator in predators:
		predator.footstep.connect(map_knowledge.add_creature_step)


func _on_objective_noise(origin: Vector2, radius: float) -> void:
	map_knowledge.add_noise(origin, radius)
	StimulusBus.emit_stimulus(StimulusBus.SOUND, origin, radius, null)


## Player footsteps reach predators through the shared stimulus bus.
func _on_player_noise(origin: Vector2, radius: float) -> void:
	StimulusBus.emit_stimulus(StimulusBus.SOUND, origin, radius, _player)


func _on_player_damaged(_amount: float, _remaining: float) -> void:
	_hits_taken += 1
	$ObjectiveProps/CureTerminal.interrupt()


func _on_specimen_struck(predator: CharacterBody2D) -> void:
	if _game_over or not _player.health.take_hit():
		return
	if _player.health.is_dead():
		predator.confirm_catch()
	else:
		predator.begin_strike_recovery()


func _on_caught() -> void:
	_end_run(false, "Caught by a specimen.\nNext step was: %s" % objectives.objective_text())


func _on_run_won() -> void:
	_end_run(true, "You escaped the bunker with the cure research.")


func _end_run(won: bool, cause: String) -> void:
	if _game_over:
		return
	_game_over = true
	_survival.stop_for_encounter()
	_player.set_controls_locked(true)
	_pause_menu.blocked = true
	_player.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	for predator in predators:
		predator.set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
	end_screen.show_result(won, cause, run_stats())


func run_stats() -> PackedStringArray:
	var seconds: int = floori((Time.get_ticks_msec() - _run_start_msec) / 1000.0)
	var minutes: int = floori(_survival.elapsed_minutes)
	var confirmed := 0
	var regions := 0
	for row: Dictionary in _player.combat.bestiary.entries():
		for region: Dictionary in row.regions:
			regions += 1
			confirmed += 1 if region.known else 0
	return PackedStringArray([
		"Play time          %d:%02d" % [floori(seconds / 60.0), seconds % 60],
		"Survived           %dh %02dm in-game" % [floori(minutes / 60.0), minutes % 60],
		"Hits taken         %d" % _hits_taken,
		"Items used         %d" % _items_used,
		"Bestiary regions   %d confirmed%s" % [confirmed, " of %d" % regions if regions > 0 else ""],
	])


func _unhandled_input(event: InputEvent) -> void:
	if _game_over and event.is_action_pressed("restart_encounter"):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()
	elif event.is_action_pressed("reveal_bunker"):
		_reveal_bunker = not _reveal_bunker
		_ambient.visible = not _reveal_bunker
		for predator in predators:
			predator.set_reveal_override(_reveal_bunker)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("predator_debug"):
		_debug_enabled = not _debug_enabled
		_specimen.set_debug_enabled(_debug_enabled)
		_debug_status.visible = _debug_enabled
		get_viewport().set_input_as_handled()
