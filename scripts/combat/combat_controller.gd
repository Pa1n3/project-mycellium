extends Node2D

const Weapon = preload("res://scripts/combat/weapon_definition.gd")
const WorldUnits = preload("res://scripts/core/world_units.gd")
const Target = preload("res://scripts/combat/combat_target.gd")
const Condition = preload("res://scripts/combat/character_condition.gd")
const Resolver = preload("res://scripts/combat/combat_resolver.gd")
const Visibility = preload("res://scripts/combat/combat_visibility.gd")
const Bestiary = preload("res://scripts/combat/combat_bestiary.gd")
const HUD = preload("res://scripts/combat/combat_hud.gd")
const Journal = preload("res://scripts/ui/bestiary_journal.gd")
const REGION_ACTIONS := [&"region_1", &"region_2", &"region_3", &"region_4"]

## DEFAULT: click a creature to lock. LOCK: auto-lock the nearest visible creature; aim the mouse toward another to switch.
enum TargetingMode { DEFAULT, LOCK }

@export var acquisition_range := 318.0
@export var lock_range := 365.0
@export var concealment_grace_seconds := 0.8
@export_group("Lock mode")
## Half-angle of the aim cone a creature must sit inside to become the new target.
@export_range(5.0, 90.0, 1.0) var lock_switch_cone_degrees: float = 35.0
## The new creature must be this much closer to the aim direction than the current one.
@export_range(0.0, 45.0, 1.0) var lock_switch_margin_degrees: float = 12.0
@export_group("")

var targeting_mode: TargetingMode = TargetingMode.DEFAULT

## Equipped weapon, or null while unarmed. Unarmed, the player can still lock a creature to observe it.
var weapon: Weapon
## Rounds in the magazine.
var loaded: int = 0
var reload_remaining: float = 0.0
var target: Target
var selected_region := 0
var cooldown := 0.0
var last_result: Dictionary = {}
var bestiary := Bestiary.new()
var _resolver := Resolver.new()
var _visibility := Visibility.new()
var _rng := RandomNumberGenerator.new()
var _clicks: Array[Vector2] = []
var _lost_for := 0.0
var _visible := false
var _has_target_ui := false
var _marker_point := Vector2.ZERO
var _trace_target := Vector2.ZERO
var _trace_remaining := 0.0
var _feedback := ""
var _feedback_remaining := 0.0
var _aim_screen_position: Vector2 = Vector2.ZERO
var _aim_moved: bool = false
var journal: Journal

@onready var _player: CharacterBody2D = get_parent()
@onready var _camera: Camera2D = $"../Camera"
@onready var _default_camera_position := _camera.position
@onready var condition: Condition = $"../CombatCondition"
@onready var _hud: HUD = $"../CombatHUD"


func _ready() -> void:
	_rng.randomize()
	_hud.region_chosen.connect(select_region)
	journal = Journal.new()
	journal.name = "BestiaryJournal"
	_hud.add_child(journal)
	journal.configure(bestiary)
	var settings := get_node_or_null(^"/root/GameSettings")
	if settings != null and bool(settings.get(&"start_in_lock_mode")):
		set_targeting_mode.call_deferred(TargetingMode.LOCK)
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded


func configure(root: Node) -> void:
	_visibility.configure(_player, root)


## Equips a weapon with a full magazine.
func equip(new_weapon: Weapon) -> void:
	weapon = new_weapon
	loaded = weapon.magazine_size
	reload_remaining = 0.0
	cooldown = 0.0


func is_reloading() -> bool:
	return reload_remaining > 0.0


func spare_rounds() -> int:
	return _player.inventory.count_of(weapon.ammo_id) if weapon != null else 0


## Starts a reload. Rounds move from the bag to the magazine when it finishes, so cancelling one costs nothing.
func start_reload() -> void:
	if weapon != null and not is_reloading() and loaded < weapon.magazine_size and spare_rounds() > 0:
		reload_remaining = weapon.reload_seconds


func weapon_label() -> String:
	return "%s  %d/%d  +%d" % [weapon.display_name, loaded, weapon.magazine_size, spare_rounds()] if weapon != null else ""


func weapon_status() -> String:
	if weapon == null:
		return "Unarmed"
	if is_reloading():
		return "Reloading %.1fs" % reload_remaining
	if loaded <= 0:
		return "Empty, R to reload" if spare_rounds() > 0 else "Out of rounds"
	return "Recovery %.1fs" % cooldown if cooldown > 0.0 else "Ready"


func _tick_reload(delta: float) -> void:
	if not is_reloading():
		return
	if _player.controls_locked():
		reload_remaining = 0.0
		return
	reload_remaining = maxf(0.0, reload_remaining - delta)
	if not is_reloading():
		loaded += _player.inventory.remove(weapon.ammo_id, weapon.magazine_size - loaded)


func has_lock() -> bool:
	return is_instance_valid(target) and target.can_be_targeted()


func cancel_target() -> void:
	target = null
	_lost_for = 0.0
	_visible = false
	_camera.position = _default_camera_position
	_clicks.clear()
	_has_target_ui = false
	_hud.hide_target()
	queue_redraw()


func select_region(index: int) -> void:
	if has_lock() and index >= 0 and index < target.anatomy.regions.size():
		selected_region = index
		_update_hud()


func cycle_region(step: int) -> void:
	if has_lock() and not target.anatomy.regions.is_empty():
		select_region(posmod(selected_region + step, target.anatomy.regions.size()))


func set_targeting_mode(mode: TargetingMode) -> void:
	if mode == targeting_mode:
		return
	targeting_mode = mode
	_aim_moved = false
	if mode == TargetingMode.DEFAULT and has_lock():
		cancel_target()
	_hud.update_mode(mode == TargetingMode.LOCK)


func toggle_targeting_mode() -> void:
	set_targeting_mode(TargetingMode.DEFAULT if targeting_mode == TargetingMode.LOCK else TargetingMode.LOCK)


func _cancel_from_input() -> void:
	if targeting_mode == TargetingMode.LOCK:
		set_targeting_mode(TargetingMode.DEFAULT)
	cancel_target()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_aim_screen_position = (event as InputEventMouseMotion).position
		_aim_moved = true
	if has_lock() and not _player.controls_locked() and event.is_action_pressed("cancel_combat"):
		_cancel_from_input()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _player.controls_locked():
		return
	if event.is_action_pressed("toggle_lock_mode"):
		toggle_targeting_mode()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("reload"):
		start_reload()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_journal"):
		journal.toggle()
		get_viewport().set_input_as_handled()
	elif journal.visible and not has_lock() and event.is_action_pressed("ui_cancel"):
		journal.toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("combat_click") and event is InputEventMouseButton:
		if _clicks.size() < 3:
			_clicks.append(get_canvas_transform().affine_inverse() * event.position)
		get_viewport().set_input_as_handled()
	elif has_lock() and event.is_action_pressed("ui_cancel"):
		_cancel_from_input()
		get_viewport().set_input_as_handled()
	elif has_lock() and event.is_action_pressed("region_next"):
		cycle_region(1)
		get_viewport().set_input_as_handled()
	elif has_lock() and event.is_action_pressed("region_previous"):
		cycle_region(-1)
		get_viewport().set_input_as_handled()
	elif has_lock():
		for index in range(REGION_ACTIONS.size()):
			if event.is_action_pressed(REGION_ACTIONS[index]):
				select_region(index)
				get_viewport().set_input_as_handled()
				break


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	_tick_reload(delta)
	_trace_remaining = maxf(0.0, _trace_remaining - delta)
	_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
	if _player.controls_locked() or not is_instance_valid(target) or not target.can_be_targeted():
		if _has_target_ui:
			cancel_target()
	elif _player.global_position.distance_to(target.global_position) > lock_range:
		cancel_target()
	else:
		_visible = _can_see(target)
		if _visible:
			_lost_for = 0.0
			_marker_point = target.global_position
		else:
			_lost_for += delta
			if _lost_for >= concealment_grace_seconds:
				cancel_target()
	if targeting_mode == TargetingMode.LOCK and not _player.controls_locked():
		_update_lock_mode()
	if not _clicks.is_empty() and not _player.controls_locked():
		_handle_world_click(_clicks.pop_front())
	_hud.update_fear(condition.fear)
	_hud.update_weapon("%s%s" % [weapon_label(), "   Reloading" if is_reloading() else ""])
	if has_lock():
		_focus_camera()
		_update_hud()
	queue_redraw()


func _handle_world_click(world_point: Vector2) -> void:
	if has_lock():
		_attack()
		return
	var nearest := INF
	var candidate: Target
	for item in get_tree().get_nodes_in_group("combat_targets"):
		var possible := item as Target
		if possible == null or not possible.can_be_targeted() or possible.anatomy.regions.is_empty():
			continue
		var click_distance := world_point.distance_to(possible.global_position)
		if click_distance >= nearest or click_distance > possible.pick_radius:
			continue
		if _player.global_position.distance_to(possible.global_position) > acquisition_range:
			continue
		if _can_see(possible):
			nearest = click_distance
			candidate = possible
	if candidate != null:
		_acquire(candidate)


func _lockable_targets() -> Array[Target]:
	var found: Array[Target] = []
	for item in get_tree().get_nodes_in_group("combat_targets"):
		var possible := item as Target
		if possible == null or not possible.can_be_targeted() or possible.anatomy.regions.is_empty():
			continue
		if _player.global_position.distance_to(possible.global_position) > acquisition_range:
			continue
		if _can_see(possible):
			found.append(possible)
	return found


func _update_lock_mode() -> void:
	if not has_lock():
		var nearest: Target = null
		var best_distance := INF
		for possible in _lockable_targets():
			var distance := _player.global_position.distance_to(possible.global_position)
			if distance < best_distance:
				best_distance = distance
				nearest = possible
		if nearest != null:
			_acquire(nearest)
	elif _aim_moved:
		var better := _target_toward_aim()
		if better != null and better != target:
			_acquire(better)
	_aim_moved = false


func _target_toward_aim() -> Target:
	var aim := get_canvas_transform().affine_inverse() * _aim_screen_position - _player.global_position
	if aim.length_squared() < 64.0:
		return null
	var current_angle := absf(aim.angle_to(target.global_position - _player.global_position))
	var cone := deg_to_rad(lock_switch_cone_degrees)
	var best: Target = null
	var best_angle := current_angle - deg_to_rad(lock_switch_margin_degrees)
	for possible in _lockable_targets():
		if possible == target:
			continue
		var angle := absf(aim.angle_to(possible.global_position - _player.global_position))
		if angle <= cone and angle < best_angle:
			best_angle = angle
			best = possible
	return best


func _acquire(candidate: Target) -> void:
	target = candidate
	selected_region = 0
	_visible = true
	_lost_for = 0.0
	_marker_point = target.global_position
	_feedback_remaining = 0.0
	bestiary.observe(target.species_id, target.display_name, target.anatomy.regions)
	_has_target_ui = true
	_hud.show_target(target.anatomy.regions)
	_focus_camera()
	_update_hud()


func _focus_camera() -> void:
	_camera.position = _player.to_local(_marker_point)


## Whether the player currently perceives a combat target (line of sight and lit). Used by the map's danger zones.
func can_perceive(node: Node2D) -> bool:
	var candidate := node as Target
	return candidate != null and candidate.can_be_targeted() and _can_see(candidate)


## Light level at a world point, as targeting judges it (0 in darkness). Predators use it to show their silhouette.
func light_level_at(point: Vector2) -> float:
	return _visibility.light_level(point)


func _can_see(candidate: Target) -> bool:
	return candidate.presentation_visible() and _visibility.can_see(candidate.global_position, candidate.reveal_override)


func _attack() -> void:
	if weapon == null or is_reloading() or loaded <= 0:
		return
	var target_position := target.global_position
	var region := target.anatomy.regions[selected_region]
	var target_seen := _can_see(target)
	last_result = _resolver.resolve(condition, weapon, target, region,
		_player.global_position.distance_to(target_position), target_seen,
		_visibility.clear_attack(target_position), cooldown, _rng)
	_feedback = last_result.reason
	_feedback_remaining = 1.6
	if not last_result.accepted:
		return
	cooldown = last_result.recovery
	loaded -= 1
	_trace_remaining = 0.10
	_trace_target = target_position
	if last_result.hit:
		bestiary.confirm(target.species_id, region.id)
	_player.noise_emitted.emit(_player.global_position, WorldUnits.tiles(weapon.noise_tiles))
	if not target.can_be_targeted():
		cancel_target()


func _update_hud() -> void:
	var region := target.anatomy.regions[selected_region]
	_hud.update_target(target.display_name, selected_region, _visible,
		bestiary.knowledge(target.species_id, region), weapon_status(),
		_feedback if _feedback_remaining > 0.0 else "")


func debug_summary() -> String:
	var lock_label := "%s / %s" % [target.species_id, target.anatomy.regions[selected_region].id] if has_lock() else "—"
	var factors: Dictionary = last_result.get("factors", {})
	var math := "—" if factors.is_empty() else "%.0f%%  Base %.2f + Skill %.2f - Fear %.2f - Fatigue %.2f - Region %.2f - Motion %.2f - Range %.2f" % [
		float(factors.probability) * 100.0, factors.base, factors.skill, factors.fear, factors.fatigue,
		factors.region, factors.motion, factors.range]
	var mode_label := "Lock" if targeting_mode == TargetingMode.LOCK else "Default"
	return "Combat %s (%s)   Fear %.0f   Recovery %.2fs   %s\nAccuracy %s" % [
		lock_label, mode_label, condition.fear, cooldown, last_result.get("reason", "—"), math]


func _draw() -> void:
	if _visible:
		draw_arc(to_local(_marker_point), 21.0, 0.0, TAU, 28, Color(0.97, 0.75, 0.40, 0.90), 1.2, true)
	if _trace_remaining > 0.0:
		draw_line(Vector2.ZERO, to_local(_trace_target), Color(1.0, 0.86, 0.55, _trace_remaining * 7.0), 1.5, true)
