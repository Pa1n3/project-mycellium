extends SceneTree
## Inventory, medkit, flashlight battery and bestiary journal checks.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_inventory_battery.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

const Item = preload("res://scripts/inventory/item_definition.gd")
const BATTERY: Item = preload("res://resources/items/battery.tres")
const MEDKIT: Item = preload("res://resources/items/medkit.tres")

var _main: Node
var _player: Node
var _failures: int = 0
var _tick: int = 0
var _charge_before: float = 0.0


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event, true)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	match _tick:
		3: _phase_inventory()
		4: _phase_drain_start()
		64: _phase_drain_check()
		66: _phase_empty()
		70: _phase_empty_check()
		72: _phase_journal()
		75: _finish()
	return false


func _phase_inventory() -> void:
	_player = _main.get_node("Player")
	var inventory: Node = _player.inventory
	var health: Node = _player.health
	_check(inventory.count_of(&"medkit") == 0, "bag starts empty")
	_check(inventory.add(MEDKIT, 5) == 0, "5 medkits fit (3-stack + 2)")
	_check(inventory.count_of(&"medkit") == 5, "count_of medkit is 5")
	_check(not inventory.use_slot(0), "medkit not consumed at full health")
	_check(inventory.count_of(&"medkit") == 5, "medkit kept when unused")
	health.take_hit()
	_check(is_equal_approx(health.health, 50.0), "hit leaves 50")
	_check(inventory.use_slot(0), "medkit used when hurt")
	_check(is_equal_approx(health.health, 100.0), "medkit heals 50 (got %.1f)" % health.health)
	_check(inventory.count_of(&"medkit") == 4, "one medkit consumed")
	inventory.clear()
	var overflow: int = inventory.add(BATTERY, 4 * inventory.slot_count + 3)
	_check(overflow == 3, "bag full returns leftover 3 (got %d)" % overflow)
	inventory.clear()
	_check(inventory.add(BATTERY, 2) == 0, "batteries added")
	var panel: Control = _player.inventory_panel
	_key(KEY_I)
	_check(panel.visible, "I opens the inventory")
	_check(not paused, "inventory does not pause the game")


func _phase_drain_start() -> void:
	var flashlight: PointLight2D = _player.flashlight
	_check(flashlight.enabled, "flashlight starts on")
	_charge_before = _player.battery.charge


func _phase_drain_check() -> void:
	var battery: Node = _player.battery
	var full_seconds: float = battery.full_charge_seconds
	var expected: float = 60.0 / float(Engine.physics_ticks_per_second) * 100.0 / full_seconds
	var drained: float = _charge_before - battery.charge
	_check(absf(drained - expected) < 0.2, "battery drains %.2f%% per second of use (got %.2f over 1s)" % [expected, drained])
	_key(KEY_I)
	_check(not _player.inventory_panel.visible, "I closes the inventory")


func _phase_empty() -> void:
	var battery: Node = _player.battery
	battery.charge = 0.001


func _phase_empty_check() -> void:
	var battery: Node = _player.battery
	var flashlight: PointLight2D = _player.flashlight
	_check(battery.charge <= 0.0 and not flashlight.enabled, "empty battery cuts the beam")
	_key(KEY_F)
	_check(not flashlight.enabled, "F cannot turn on a dead flashlight")
	var inventory: Node = _player.inventory
	_check(inventory.use_slot(0), "battery used on dead flashlight")
	_check(is_equal_approx(battery.charge, 100.0), "battery restores full charge")
	_check(not inventory.use_slot(0), "second battery not wasted at full charge")
	_key(KEY_F)
	_check(flashlight.enabled, "F turns the recharged flashlight on")
	battery.charge = 10.0
	battery._apply_energy()
	_check(battery.is_low() and flashlight.energy < battery._base_energy, "low charge dims the beam")


func _phase_journal() -> void:
	var combat: Node = _player.combat
	var journal: Control = combat.journal
	_key(KEY_B)
	_check(journal.visible, "B opens the bestiary journal")
	var target: Node = _main.find_child("CombatTarget", true, false)
	combat.bestiary.observe(target.species_id, target.display_name, target.anatomy.regions)
	combat.bestiary.confirm(target.species_id, &"torso")
	var rows: Array[Dictionary] = combat.bestiary.entries()
	_check(rows.size() == 1 and rows[0].name == "Specimen 01", "journal lists Specimen 01")
	if rows.size() == 1:
		var known := 0
		for region: Dictionary in rows[0].regions:
			known += 1 if region.known else 0
		_check(known == 1, "only the hit region is confirmed (got %d)" % known)
	_key(KEY_B)
	_check(not journal.visible, "B closes the journal")


func _finish() -> void:
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
