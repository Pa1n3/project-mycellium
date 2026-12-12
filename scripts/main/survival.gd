extends CanvasLayer

const SleepJournal = preload("res://scripts/main/sleep_journal.gd")
const FAST_FORWARD_SECONDS := 2.0
const FADE_SECONDS := 0.45
const MAX_STEPS_PER_TICK := 5

@export_range(0.01, 60.0, 0.01) var minutes_per_second := 1.0
@export_range(0.0, 100.0, 0.01) var awake_fatigue_per_minute := 0.12
@export_range(0.0, 100.0, 0.01) var sprint_fatigue_per_minute := 0.52
@export_range(0.0, 100.0, 0.01) var rest_recovery_per_minute := 0.35
## Health restored per in-game minute of rest (25 per hour by default).
@export_range(0.0, 10.0, 0.01) var rest_heal_per_minute: float = 25.0 / 60.0

@export_range(1.0, 15.0, 1.0) var sleep_step_minutes := 5.0
@export_range(20.0, 500.0, 1.0) var sleep_hearing_distance := 235.0
@export_range(0.0, 1.0, 0.01) var sleep_hearing_threshold := 0.13
@export_range(0.0, 1.0, 0.01) var sleep_obstruction_factor := 0.38

var elapsed_minutes := 0.0
var fatigue := 0.0
var predator_at_rest_start: Dictionary = {}
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _entrance: Area2D
var _shelter_door: Area2D
var _journal := SleepJournal.new()
var _sleep_budget := 0.0
var _sleep_ready := false
var _fade: Tween
var _rest_start_minutes := 0.0
var _rest_start_fatigue := 0.0
var _rest_start_health: float = 0.0
var _remaining_minutes := 0.0
var _rest_minutes_per_second := 0.0

@onready var _blackout: CanvasLayer = $SleepBlackout
@onready var _black: ColorRect = $SleepBlackout/Black
@onready var _status: Label = $Status
@onready var _menu: PanelContainer = $RestMenu
@onready var _options: VBoxContainer = $RestMenu/Options
@onready var _summary: PanelContainer = $SleepSummary
@onready var _summary_text: Label = $SleepSummary/Content/Report
@onready var _dismiss: Button = $SleepSummary/Content/Dismiss


func _ready() -> void:
	for hours in [2, 4, 6]:
		_options.get_node("Rest%d" % hours).pressed.connect(_start_rest.bind(hours))
	_options.get_node("Cancel").pressed.connect(_cancel_menu)
	_dismiss.pressed.connect(_dismiss_summary)


func configure(player: CharacterBody2D, specimen: CharacterBody2D, entrance: Area2D, door: Area2D) -> void:
	_player = player
	_specimen = specimen
	_entrance = entrance
	_shelter_door = door
	_specimen.connect("sleep_activity", _on_sleep_activity)
	_update_hud()


func open_menu() -> void:
	if not is_physics_processing() or is_resting() or _blackout.visible or _summary.visible:
		return
	_player.set_controls_locked(true)
	_menu.show()
	_options.get_node("Rest2").grab_focus()


func _cancel_menu() -> void:
	_menu.hide()
	_player.set_controls_locked(false)


func _start_rest(hours: int) -> void:
	if not _menu.visible:
		return
	_menu.hide()
	_journal.events.clear()
	_rest_start_minutes = elapsed_minutes
	_rest_start_fatigue = fatigue
	_rest_start_health = _player.health.health
	_sleep_budget = 0.0
	_remaining_minutes = float(hours * 60)
	_sleep_ready = false
	_black.color.a = 0.0
	_blackout.show()
	_fade_blackout(1.0, _start_fast_forward)
	_rest_minutes_per_second = _remaining_minutes / FAST_FORWARD_SECONDS


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	if is_resting():
		if _sleep_ready:
			_tick_sleep(delta)
	else:
		var minutes := minutes_per_second * delta
		var rate := maxf(sprint_fatigue_per_minute, awake_fatigue_per_minute) if _player.is_sprinting else awake_fatigue_per_minute
		elapsed_minutes += minutes
		fatigue = minf(100.0, fatigue + minutes * rate)
	_update_hud()


func _fade_blackout(alpha: float, finished: Callable) -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_fade.tween_property(_black, "color:a", alpha, FADE_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade.tween_callback(finished)


func _start_fast_forward() -> void:
	predator_at_rest_start = {
		"position": _specimen.global_position,
		"state": _specimen.state,
	}
	_specimen.begin_sleep_simulation(_entrance.global_position, _entrance.visit_radius(), _shelter_door)
	_sleep_ready = true


func _tick_sleep(delta: float) -> void:
	_sleep_budget = minf(_remaining_minutes, _sleep_budget + delta * _rest_minutes_per_second)
	for i in range(MAX_STEPS_PER_TICK):
		var step := minf(sleep_step_minutes, _remaining_minutes)
		if _sleep_budget + 0.0001 < step:
			return
		var simulated: float = _specimen.advance_sleep(step, elapsed_minutes)
		elapsed_minutes += simulated
		fatigue = maxf(0.0, fatigue - simulated * rest_recovery_per_minute)
		_player.health.heal(simulated * rest_heal_per_minute)
		_remaining_minutes = maxf(0.0, _remaining_minutes - simulated)
		_sleep_budget = maxf(0.0, _sleep_budget - simulated)
		if _specimen.sleep_interrupted:
			_finish_rest("Rest interrupted")
			return
		if _remaining_minutes < 0.0001:
			_finish_rest("Rest complete")
			return


func _finish_rest(message: String) -> void:
	_remaining_minutes = 0.0
	_sleep_ready = false
	_specimen.finish_sleep_simulation()
	var slept := floori(elapsed_minutes - _rest_start_minutes + 0.0001)
	var recovered := roundi(_rest_start_fatigue - fatigue)
	var healed := roundi(_player.health.health - _rest_start_health)
	_summary_text.text = "%s\nRested: %dh %02dm   Fatigue recovered: %d   Health recovered: %d\n\n%s" % [
		message, floori(slept / 60.0), slept % 60, recovered, healed, _journal.summary()]
	if message == "Rest interrupted":
		_player.set_controls_locked(false)
	_fade_blackout(0.0, _show_summary.bind(message == "Rest complete"))


func _show_summary(focus_dismiss: bool) -> void:
	_blackout.hide()
	_summary.show()
	if focus_dismiss:
		_dismiss.grab_focus()


func _dismiss_summary() -> void:
	_summary.hide()
	_player.set_controls_locked(false)


func _on_sleep_activity(kind: String, origin: Vector2, intensity: float, minute: float) -> void:
	var attenuation := maxf(0.0, 1.0 - origin.distance_to(_player.global_position) / sleep_hearing_distance)
	var ray := PhysicsRayQueryParameters2D.create(_player.global_position, origin, 1)
	if not _player.get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		attenuation *= sleep_obstruction_factor
	var perceived := intensity > 0.0 and intensity * attenuation >= sleep_hearing_threshold
	_journal.record(kind, origin, intensity, minute, perceived)
	if kind == "approach" and _entrance.record_visit():
		_journal.record("evidence", _entrance.global_position, 0.0, minute, false)


func recent_sleep_events() -> String:
	var lines := PackedStringArray()
	for i in range(maxi(0, _journal.events.size() - 3), _journal.events.size()):
		var event := _journal.events[i]
		lines.append("%.1f %s%s" % [event.minute, event.type, " (heard)" if event.perceived else ""])
	return " · ".join(lines)


func is_resting() -> bool:
	return _remaining_minutes > 0.0


func stop_for_encounter() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_blackout.hide()
	_sleep_ready = false
	_remaining_minutes = 0.0
	set_physics_process(false)
	_menu.hide()
	_summary.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _summary.visible and event.is_action_pressed("ui_cancel"):
		_dismiss_summary()
		get_viewport().set_input_as_handled()
	elif _menu.visible and event.is_action_pressed("ui_cancel"):
		_cancel_menu()
		get_viewport().set_input_as_handled()


func _update_hud() -> void:
	var total_minutes := floori(elapsed_minutes + 0.00001)
	var condition := "Rested"
	if fatigue >= 90.0:
		condition = "Critical"
	elif fatigue >= 70.0:
		condition = "Exhausted"
	elif fatigue >= 40.0:
		condition = "Tired"
	_status.text = "%02d:%02d   Fatigue %d/100 · %s" % [
		floori(total_minutes / 60.0), total_minutes % 60, floori(fatigue), condition]
