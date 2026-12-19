extends Node2D
## Lunger test room: an open 24 x 16 tile room with two pillars, a barricaded closet (north), a welded bulkhead
## (south) with a sleeping Specimen in the corridor behind it, and wall lamps. Wires the player, the Lunger and the
## Specimen the way the encounter does, on a local game clock (1 game minute per second, like Survival).
## Keys: F3 toggles the debug overlay (state, last known position, planned dash line, leash), G toggles god mode
## (hits still push but take no health; on by default here), Backspace restarts (R reloads the pistol).

const StimulusBus = preload("res://scripts/core/stimulus_bus.gd")
const PISTOL = preload("res://resources/weapons/pistol.tres")
const ROUNDS = preload("res://resources/items/pistol_rounds.tres")

var clock_minutes: float = 0.0
var doors: Array[Node] = []

@onready var bunker: Node2D = $Bunker
@onready var player: CharacterBody2D = $Player
@onready var lunger: CharacterBody2D = $Lunger
@onready var specimen: CharacterBody2D = $Specimen01
@onready var barricade: StaticBody2D = $Bunker/Barricade


func _ready() -> void:
	for child in bunker.get_children():
		if child.has_signal("bulkhead_changed"):
			doors.append(child)
			child.connect("bulkhead_changed", _on_bulkhead_changed)
	var clock := func() -> float: return clock_minutes
	player.combat.configure(self)
	player.combat.equip(PISTOL)
	player.inventory.add(ROUNDS, 48)
	player.combat.condition.configure(func() -> float: return 0.0, clock, func() -> bool: return false, _threatened)
	player.connect("noise_emitted", _on_player_noise)
	player.health.died.connect(_on_player_died)
	player.health.set_god_mode(true)
	lunger.configure(player, bunker, bunker.get_node("Walls"), doors, clock)
	lunger.struck_player.connect(_on_lunger_struck)
	var patrol: Array[Vector2] = []
	for marker: Node2D in $SpecimenPatrol.get_children():
		patrol.append(marker.global_position)
	specimen.configure(player, bunker, bunker.get_node("Walls"), doors, patrol, clock)
	specimen.struck_player.connect(_on_specimen_struck)
	barricade.broken.connect(func(_at: Vector2) -> void: _navigation_changed())


func _physics_process(delta: float) -> void:
	clock_minutes += delta


func _threatened() -> bool:
	return lunger.state_name() != &"Idle" or specimen.threatens_player()


func _on_player_noise(origin: Vector2, radius: float) -> void:
	StimulusBus.emit_stimulus(StimulusBus.SOUND, origin, radius, player)


func _on_bulkhead_changed(origin: Vector2, radius: float) -> void:
	_navigation_changed()
	StimulusBus.emit_stimulus(StimulusBus.SOUND, origin, radius, null)


func _navigation_changed() -> void:
	lunger.navigation_changed()
	specimen.navigation_changed()


func _on_lunger_struck(damage: float, knockback: Vector2) -> void:
	player.health.take_damage(damage, knockback)


func _on_specimen_struck() -> void:
	if not player.health.take_hit():
		return
	if player.health.is_dead():
		specimen.confirm_catch()
	else:
		specimen.begin_strike_recovery()


func _on_player_died() -> void:
	player.set_controls_locked(true)
	get_tree().create_timer(2.0).timeout.connect(get_tree().reload_current_scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("predator_debug"):
		var enabled: bool = not lunger.debug_enabled
		lunger.set_debug_enabled(enabled)
		specimen.set_debug_enabled(enabled)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_G:
		player.health.set_god_mode(not player.health.god_mode)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_BACKSPACE:
		get_tree().reload_current_scene()
		get_viewport().set_input_as_handled()
