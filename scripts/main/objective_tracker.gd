extends CanvasLayer
## Alpha objective chain: restore power, download the cure research (which also issues the gate keycard), unlock the
## escape tunnel gate in the yard, survive until it opens, escape through it. Props signal up; the tracker gates them by calling down.

signal objective_changed(text: String)
signal run_won

enum Step { RESTORE_POWER, DOWNLOAD_CURE, CALL_LIFT, WAIT_FOR_LIFT, BOARD_LIFT, DONE }

var step: Step = Step.RESTORE_POWER
var has_cure: bool = false
var has_keycard: bool = false
var _breaker: Node2D
var _terminal: Node2D
var _lift: Node2D
var _label: Label


func _ready() -> void:
	layer = 4
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.77))
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.offset_left = -320.0
	_label.offset_right = 320.0
	_label.offset_top = 44.0


func configure(breaker: Node2D, terminal: Node2D, lift: Node2D) -> void:
	_breaker = breaker
	_terminal = terminal
	_lift = lift
	breaker.connect("activated", _on_power_restored)
	terminal.connect("download_completed", _on_cure_downloaded)
	lift.connect("called", _set_step.bind(Step.WAIT_FOR_LIFT))
	lift.connect("arrived", _set_step.bind(Step.BOARD_LIFT))
	lift.connect("boarded", _on_boarded)
	_set_step(Step.RESTORE_POWER)


func objective_text() -> String:
	match step:
		Step.RESTORE_POWER:
			return "Restore power at the Generator Room breaker (Level -1)"
		Step.DOWNLOAD_CURE:
			return "Download the cure research at the Laboratory terminal"
		Step.CALL_LIFT:
			return "Take the cure back out to the yard and unlock the tunnel gate"
		Step.WAIT_FOR_LIFT:
			return "Survive until the tunnel gate opens (%ds)" % ceili(_lift.arriving_in)
		Step.BOARD_LIFT:
			return "The gate is open. Escape through the tunnel"
	return "Escaped with the cure"


## World position of the prop for the current step, or null when the run is over.
func objective_position() -> Variant:
	match step:
		Step.RESTORE_POWER:
			return _breaker.global_position
		Step.DOWNLOAD_CURE:
			return _terminal.global_position
		Step.CALL_LIFT, Step.WAIT_FOR_LIFT, Step.BOARD_LIFT:
			return _lift.global_position
	return null


func _process(_delta: float) -> void:
	if step == Step.WAIT_FOR_LIFT:
		_label.text = "Objective: " + objective_text()


func _set_step(next: Step) -> void:
	step = next
	_label.text = "Objective: " + objective_text()
	objective_changed.emit(objective_text())


func _on_power_restored() -> void:
	if step != Step.RESTORE_POWER:
		return
	_terminal.set_powered(true)
	_set_step(Step.DOWNLOAD_CURE)


func _on_cure_downloaded() -> void:
	has_cure = true
	has_keycard = true
	_lift.set_unlocked(true)
	_set_step(Step.CALL_LIFT)


func _on_boarded() -> void:
	_set_step(Step.DONE)
	run_won.emit()
