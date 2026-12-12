extends SceneTree
## Player health check: a hit removes half health, the specimen pauses, invulnerability blocks repeat hits,
## and the second landed hit ends the encounter.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_player_health.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

var _main: Node
var _player: Node2D
var _specimen: Node2D
var _health: Node
var _failure: CanvasItem
var _failures: int = 0
var _tick: int = 0
var _first_hit_tick: int = -1
var _second_hit_tick: int = -1
var _done: bool = false


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _physics_process(_delta: float) -> bool:
	if _done:
		return false
	_tick += 1
	if _tick == 3:
		_player = _main.get_node("Player")
		_specimen = _main.get_node("Specimen01")
		_health = _player.get_node("Health")
		_failure = _main.get_node("EndScreen").get_child(0)
		_check(is_equal_approx(_health.health, 100.0), "starts at full health")
		_specimen.global_position = _player.global_position + Vector2(8, 0)
		_specimen.reset_physics_interpolation()
	elif _tick > 3:
		if _first_hit_tick < 0 and _health.health < 100.0:
			_first_hit_tick = _tick
			_check(is_equal_approx(_health.health, 50.0), "first hit removes half health (got %.1f)" % _health.health)
			_check(_specimen.is_recovering_from_strike(), "specimen pauses after a landed hit")
			_check(_health.is_invulnerable(), "player is invulnerable after a hit")
			_check(not _failure.visible, "first hit does not end the encounter")
		elif _first_hit_tick > 0 and _second_hit_tick < 0:
			if _health.health < 50.0:
				_second_hit_tick = _tick
				var seconds := float(_second_hit_tick - _first_hit_tick) / float(Engine.physics_ticks_per_second)
				_check(seconds >= _health.invulnerable_seconds - 0.05,
					"no second hit inside invulnerability (came after %.2fs)" % seconds)
				_check(_health.is_dead(), "second hit kills (health %.1f)" % _health.health)
			elif _tick - _first_hit_tick == 30:
				_specimen.global_position = _player.global_position + Vector2(8, 0)
				_specimen.reset_physics_interpolation()
		elif _second_hit_tick > 0 and _tick - _second_hit_tick == 5:
			_check(_failure.visible, "death shows the failure screen")
			_finish()
		if _tick > 600 and not _done:
			_check(false, "timed out (first hit tick %d, second %d)" % [_first_hit_tick, _second_hit_tick])
			_finish()
	return false


func _finish() -> void:
	_done = true
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
