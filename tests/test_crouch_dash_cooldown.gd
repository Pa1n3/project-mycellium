extends SceneTree
## Crouch-dash (roll) chain limit and cooldown check.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_crouch_dash_cooldown.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

var _player: CharacterBody2D
var _failures: int = 0
var _started: bool = false


func _initialize() -> void:
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	root.add_child(_player)


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run()
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
	return false


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _roll() -> bool:
	if not _player.can_crouch_dash():
		return false
	_player._start_crouch_dash()
	_player._finish_crouch_dash()
	return true


func _run() -> void:
	var limit: int = _player.crouch_dash_chain_limit
	var cooldown: float = _player.crouch_dash_cooldown_seconds
	_check(limit == 2, "default chain limit is 2 (got %d)" % limit)
	_check(_roll(), "first roll allowed")
	_check(_roll(), "second roll allowed")
	_check(not _roll(), "third roll blocked by cooldown")
	_check(_player.crouch_dash_cooldown_remaining() > 0.0, "cooldown reported after chain")
	_player._tick_crouch_dash_chain(cooldown * 0.5)
	_check(not _roll(), "still blocked halfway through cooldown")
	_player._tick_crouch_dash_chain(cooldown * 0.5 + 0.01)
	_check(_roll(), "roll available again after cooldown")
	_player._tick_crouch_dash_chain(cooldown + 0.01)
	_check(_roll() and _roll(), "single roll then a pause resets the chain")
	_check(not _player.crouched, "dash pose ends after finish")
