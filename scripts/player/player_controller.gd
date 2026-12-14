extends CharacterBody2D

enum MovementMode { WALK, SPRINT, SLOW, CROUCH }

const Item = preload("res://scripts/inventory/item_definition.gd")
const Inventory = preload("res://scripts/inventory/inventory.gd")
const InventoryPanel = preload("res://scripts/inventory/inventory_panel.gd")
const BEAM_HALF_SIZE := 192
const BEAM_RADIUS := 190.0

signal noise_emitted(origin: Vector2, radius: float)

@export var movement_speed: float = 190.0
@export var sprint_speed: float = 274.0
@export var sprint_noise_radius: float = 210.0
@export var sprint_step_distance: float = 78.0
@export var walk_noise_radius := 78.0
@export var slow_noise_radius := 39.0
@export var crouch_noise_radius := 18.0
@export var slow_speed_multiplier := 0.62
@export_range(1.0, 360.0, 1.0) var crouch_dash_distance := 120.0
@export_range(0.08, 1.0, 0.01) var crouch_dash_seconds := 0.20
## Rolls allowed back to back before the cooldown blocks further rolls.
@export_range(1, 5, 1) var crouch_dash_chain_limit: int = 2
## Seconds after the last roll before the chain resets and rolling is available again.
@export_range(0.1, 10.0, 0.05) var crouch_dash_cooldown_seconds: float = 2.5
@export var target_lock_speed_multiplier := 0.68

@export_group("Flashlight")
@export_range(50.0, 900.0, 1.0) var flashlight_range := 355.0
@export_range(10.0, 140.0, 1.0) var flashlight_cone_degrees := 40.0

var is_sprinting := false
var crouched: bool:
	get: return _dash_remaining > 0.0
var movement_mode := MovementMode.WALK
var _controls_locked := false
## Knockback velocity from enemy hits, added to movement and decaying to zero.
var _knockback := Vector2.ZERO
const KNOCKBACK_DECAY := 1400.0
var _aim_screen_position: Vector2
var _until_footstep := 0.0
var _dash_direction := Vector2.ZERO
var _dash_remaining := 0.0
var _dash_chain_count: int = 0
var _dash_chain_timer: float = 0.0

@onready var combat = $CombatController
@onready var health: Node = $Health
@onready var battery: Node = $FlashlightBattery
@onready var inventory: Inventory = $Inventory
@onready var inventory_panel: InventoryPanel = $HUD/InventoryPanel
@onready var flashlight: PointLight2D = $Flashlight
@onready var reach: Area2D = $InteractionReach
@onready var prompt: Label = $HUD/Prompt


func _ready() -> void:
	add_to_group("player")
	_aim_screen_position = get_viewport().get_mouse_position()
	_build_flashlight_texture()
	inventory.applier = apply_item
	inventory_panel.configure(inventory, battery, combat, flashlight)


## Applies an item's effect. Returns true when it did something, so the inventory consumes it.
func apply_item(item: Item) -> bool:
	match item.effect:
		Item.Effect.HEAL:
			return health.heal(item.amount)
		Item.Effect.RECHARGE_FLASHLIGHT:
			return battery.recharge(item.amount)
	return false


func _build_flashlight_texture() -> void:
	var beam := Image.create_empty(BEAM_HALF_SIZE * 2, BEAM_HALF_SIZE * 2, false, Image.FORMAT_RGBA8)
	for y in range(beam.get_height()):
		for x in range(BEAM_HALF_SIZE, beam.get_width()):
			var offset := Vector2(x - BEAM_HALF_SIZE, y - BEAM_HALF_SIZE) / BEAM_RADIUS
			beam.set_pixel(x, y, Color(1.0, 1.0, 1.0, _beam_alpha(offset)))
	flashlight.texture = ImageTexture.create_from_image(beam)
	flashlight.texture_scale = flashlight_range / BEAM_RADIUS


func flashlight_alpha(local_position: Vector2) -> float:
	return _beam_alpha(local_position / flashlight_range)


func _beam_alpha(offset: Vector2) -> float:
	var outer_angle := deg_to_rad(flashlight_cone_degrees * 0.5)
	var cone := 1.0 - smoothstep(outer_angle * 0.73, outer_angle, absf(offset.angle()))
	return cone * (1.0 - smoothstep(0.12, 1.0, offset.length()))


func controls_locked() -> bool:
	return _controls_locked


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if locked:
		combat.cancel_target()
		if crouched:
			_finish_crouch_dash()
		velocity = Vector2.ZERO
		is_sprinting = false
		_until_footstep = 0.0
		prompt.text = ""


func _physics_process(delta: float) -> void:
	_tick_crouch_dash_chain(delta)
	if _controls_locked:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var locked: bool = combat.has_lock()
	var mode := _requested_movement_mode(locked)
	if mode != movement_mode:
		movement_mode = mode
		_until_footstep = 0.0
	var speed := movement_speed
	var noise := walk_noise_radius
	match movement_mode:
		MovementMode.SPRINT:
			speed = sprint_speed
			noise = sprint_noise_radius
		MovementMode.SLOW:
			speed *= slow_speed_multiplier
			noise = slow_noise_radius
		MovementMode.CROUCH:
			noise = crouch_noise_radius
	if locked:
		speed *= target_lock_speed_multiplier
	var start := global_position
	if _dash_remaining > 0.0:
		_advance_crouch_dash(delta)
	else:
		velocity = direction * speed + _knockback
		move_and_slide()
	_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	var moved := global_position.distance_to(start)
	is_sprinting = movement_mode == MovementMode.SPRINT and moved > 0.1
	if moved > 0.1:
		_until_footstep -= moved
		if _until_footstep <= 0.0:
			_until_footstep = sprint_step_distance
			noise_emitted.emit(global_position, noise)
	else:
		_until_footstep = 0.0

	var target := _nearest_interactable()
	prompt.text = target.get_interaction_prompt() if target != null else ""


func _advance_crouch_dash(delta: float) -> void:
	var distance := minf(_dash_remaining, crouch_dash_distance * delta / crouch_dash_seconds)
	var motion := _dash_direction * distance
	velocity = motion / delta
	var collision := move_and_collide(motion)
	_dash_remaining -= distance
	if collision != null or _dash_remaining <= 0.001:
		_finish_crouch_dash()


## Pushes the player (px/s), fading out over a short moment.
func apply_knockback(impulse: Vector2) -> void:
	_knockback = impulse


func can_crouch_dash() -> bool:
	return not crouched and _dash_chain_count < crouch_dash_chain_limit


func crouch_dash_cooldown_remaining() -> float:
	return _dash_chain_timer if _dash_chain_count >= crouch_dash_chain_limit else 0.0


func _tick_crouch_dash_chain(delta: float) -> void:
	if _dash_chain_count == 0:
		return
	_dash_chain_timer = maxf(0.0, _dash_chain_timer - delta)
	if _dash_chain_timer <= 0.0:
		_dash_chain_count = 0


func _start_crouch_dash() -> void:
	if not can_crouch_dash():
		return
	_dash_chain_count += 1
	_dash_chain_timer = crouch_dash_cooldown_seconds
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_direction = Vector2.LEFT.rotated(flashlight.rotation) if direction.is_zero_approx() else direction.normalized()
	_dash_remaining = crouch_dash_distance
	$Suit.scale = Vector2(0.86, 0.70)
	$Visor.scale = Vector2(0.86, 0.70)


func _finish_crouch_dash() -> void:
	_dash_remaining = 0.0
	$Suit.scale = Vector2.ONE
	$Visor.scale = Vector2.ONE


func _requested_movement_mode(locked: bool) -> MovementMode:
	if crouched:
		return MovementMode.CROUCH
	if Input.is_action_pressed("slow_walk"):
		return MovementMode.SLOW
	if not locked and Input.is_action_pressed("sprint"):
		return MovementMode.SPRINT
	return MovementMode.WALK


func _process(_delta: float) -> void:
	var aim_world := get_canvas_transform().affine_inverse() * _aim_screen_position
	var aim := aim_world - global_position
	if aim.length_squared() > 1.0:
		flashlight.rotation = aim.angle()


func _input(event: InputEvent) -> void:
	if not _controls_locked and event is InputEventMouseMotion:
		_aim_screen_position = event.position


func _unhandled_input(event: InputEvent) -> void:
	if _controls_locked:
		return
	if event.is_action_pressed("crouch"):
		_start_crouch_dash()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_flashlight"):
		if flashlight.enabled or battery.can_power():
			flashlight.enabled = not flashlight.enabled
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_inventory"):
		inventory_panel.toggle()
		get_viewport().set_input_as_handled()
	elif inventory_panel.visible and event.is_action_pressed("ui_cancel"):
		inventory_panel.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		var target := _nearest_interactable()
		if target != null:
			target.interact()
			get_viewport().set_input_as_handled()


func _nearest_interactable() -> Area2D:
	var nearest: Area2D
	var nearest_distance := INF
	for area in reach.get_overlapping_areas():
		if not area.has_method("interact") or not area.has_method("get_interaction_prompt"):
			continue
		var distance := global_position.distance_squared_to(area.global_position)
		if distance < nearest_distance:
			nearest = area
			nearest_distance = distance
	return nearest
