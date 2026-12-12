extends SceneTree
## C0.02 regression checks with health and strike recovery in place:
## pickups sit on open floor and can be collected, glass and a closed bulkhead stop strikes, an open bulkhead
## lets the specimen strike, and rest at the cot heals 25 health per hour behind the closed bulkhead.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_c002_regressions.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

const SOLID := 1 | 16
## World positions (bunker offset (58, 21) applied). Shelter glass spans y 254-268, Security bulkhead at (238, 261).
const GLASS_INSIDE := Vector2(338, 241)
const GLASS_OUTSIDE := Vector2(338, 282)
const DOOR_INSIDE := Vector2(238, 238)
const DOOR_OUTSIDE := Vector2(238, 286)

var _main: Node
var _player: CharacterBody2D
var _specimen: CharacterBody2D
var _door: Node
var _survival: Node
var _failures: int = 0
var _tick: int = 0
var _phase_start: int = 0
var _phase: String = "setup"


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _place(body: CharacterBody2D, point: Vector2) -> void:
	body.global_position = point
	body.velocity = Vector2.ZERO
	body.reset_physics_interpolation()


func _start(phase: String) -> void:
	_phase = phase
	_phase_start = _tick


func _elapsed() -> int:
	return _tick - _phase_start


func _physics_process(_delta: float) -> bool:
	_tick += 1
	match _phase:
		"setup":
			if _tick == 3:
				_setup()
		"glass":
			_hold(GLASS_INSIDE, GLASS_OUTSIDE)
			if _elapsed() == 120:
				_check(is_equal_approx(_player.health.health, 100.0), "glass blocks strikes (health %.0f)" % _player.health.health)
				_start("door_closed")
		"door_closed":
			_hold(DOOR_INSIDE, DOOR_OUTSIDE)
			if _elapsed() == 120:
				_check(not _door.is_open, "security bulkhead still closed")
				_check(is_equal_approx(_player.health.health, 100.0), "closed bulkhead blocks strikes (health %.0f)" % _player.health.health)
				_door.interact()
				_start("door_open")
		"door_open":
			_place(_player, DOOR_INSIDE)
			if _elapsed() == 2:
				_place(_specimen, DOOR_INSIDE + Vector2(0, 30))
			if _player.health.health < 100.0 or _elapsed() == 240:
				_check(_door.is_open, "bulkhead opened")
				_check(is_equal_approx(_player.health.health, 50.0), "open bulkhead lets the specimen strike (health %.0f)" % _player.health.health)
				_place(_specimen, Vector2(930, 138))
				_place(_player, Vector2(150, 160))
				_start("rest_setup")
		"rest_setup":
			if _elapsed() == 100:
				_check(is_equal_approx(_player.health.health, 50.0), "specimen moved away before a second strike")
				_place(_player, Vector2(150, 160))
				if _door.is_open:
					_door.interact()
			if _elapsed() == 102:
				_check(not _door.is_open, "bulkhead closed again for rest")
				_survival.open_menu()
				_survival._start_rest(2)
				_start("resting")
		"resting":
			var summary: Control = _survival.get_node("SleepSummary")
			if summary.visible:
				var report: String = _survival.get_node("SleepSummary/Content/Report").text
				_check(report.begins_with("Rest complete"), "2-hour rest completes behind the closed bulkhead (%s)" % report.get_slice("\n", 0))
				_check(is_equal_approx(_player.health.health, 100.0), "2-hour rest heals 50 (health %.1f)" % _player.health.health)
				_check(report.contains("Health recovered: 50"), "summary reports health recovered")
				_finish()
			elif _elapsed() > 900:
				_check(false, "rest did not finish in time (menu %s resting %s ready %s blackout %s remaining %.1f locked %s)" % [
					_survival.get_node("RestMenu").visible, _survival.is_resting(), _survival._sleep_ready,
					_survival.get_node("SleepBlackout").visible, _survival._remaining_minutes, _player.controls_locked()])
				_finish()
	return false


func _finish() -> void:
	_phase = "done"
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _hold(player_point: Vector2, specimen_point: Vector2) -> void:
	_place(_player, player_point)
	if _elapsed() % 10 == 0:
		_place(_specimen, specimen_point)


func _setup() -> void:
	_player = _main.get_node("Player")
	_specimen = _main.get_node("Specimen01")
	_door = _main.get_node("Bunker/SecurityDoor")
	_survival = _main.get_node("Survival")
	var space := _player.get_world_2d().direct_space_state
	var pickups := get_nodes_in_group("item_pickups")
	_check(pickups.size() == 4, "4 pickups placed (got %d)" % pickups.size())
	for pickup: Area2D in pickups:
		var query := PhysicsPointQueryParameters2D.new()
		query.position = pickup.global_position
		query.collision_mask = SOLID
		_check(space.intersect_point(query).is_empty(), "%s is on open floor at %s" % [pickup.name, pickup.global_position])
	var first: Area2D = pickups[0]
	var item_id: StringName = first.item.id
	first.interact()
	_check(_player.inventory.count_of(item_id) == 1, "E on a pickup adds it to the bag")
	_check(first.is_queued_for_deletion(), "collected pickup is removed")
	_check(not _door.is_open, "security bulkhead starts closed")
	_start("glass")
