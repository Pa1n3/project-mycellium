extends Node

@export var proficiency := 0.09
@export var threatened_fear_per_second := 21.0
@export var calm_fear_per_second := 9.0
@export var safe_sleep_fear_per_minute := 0.45

var fear := 0.0
var _fatigue: Callable
var _clock: Callable
var _resting: Callable
var _threat: Callable
var _last_minute := 0.0
var _was_resting := false


func configure(fatigue_reader: Callable, clock: Callable, resting: Callable, threat: Callable) -> void:
	_fatigue = fatigue_reader
	_clock = clock
	_resting = resting
	_threat = threat
	_last_minute = now()


func fatigue() -> float:
	return float(_fatigue.call()) if _fatigue.is_valid() else 0.0


func now() -> float:
	return float(_clock.call()) if _clock.is_valid() else 0.0


func _physics_process(delta: float) -> void:
	if not _threat.is_valid():
		return
	var minute := now()
	var asleep: bool = _resting.call()
	var danger: bool = _threat.call()
	if asleep or _was_resting:
		if not danger:
			fear = maxf(0.0, fear - maxf(0.0, minute - _last_minute) * safe_sleep_fear_per_minute)
	else:
		var rate := threatened_fear_per_second if danger else -calm_fear_per_second
		fear = clampf(fear + rate * delta, 0.0, 100.0)
	_last_minute = minute
	_was_resting = asleep
