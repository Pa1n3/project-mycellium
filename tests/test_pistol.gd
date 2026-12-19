extends SceneTree
## Pistol checks: unarmed start, pickup, magazine, reload from the bag, damage and shot noise.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/test_pistol.gd
## Exit 0 = pass. Each FAIL line names the broken behaviour.

const Target = preload("res://scripts/combat/combat_target.gd")
const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")
const Region = preload("res://scripts/combat/combat_region.gd")
const PISTOL = preload("res://resources/weapons/pistol.tres")
const ROUNDS = preload("res://resources/items/pistol_rounds.tres")

var _main: Node
var _player: Node2D
var _combat: Node
var _target: Target
var _noises: Array[float] = []
var _failures: int = 0
var _tick: int = 0


func _initialize() -> void:
	_main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		print("FAIL: " + label)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	match _tick:
		3: _phase_unarmed()
		5: _phase_pickup()
		7: _phase_fire()
		10: _phase_reload_start()
		70: _phase_reload_midway()
		140: _phase_reload_done()
		145: _finish()
	return false


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event, true)


func _make_target() -> void:
	var region: Region = Region.new()
	region.id = &"torso"
	region.display_name = "Torso"
	region.injury = 27.0
	var body := CharacterBody2D.new()
	body.collision_layer = 0
	body.collision_mask = 0
	var anatomy: Anatomy = Anatomy.new()
	anatomy.regions.append(region)
	body.add_child(anatomy)
	_target = Target.new()
	_target.species_id = &"dummy"
	_target.anatomy = anatomy
	_target.reveal_override = true
	body.add_child(_target)
	_main.add_child(body)
	body.global_position = _player.global_position + Vector2(50.0, 0.0)


func _phase_unarmed() -> void:
	_player = _main.get_node("Player")
	_combat = _player.combat
	_player.connect("noise_emitted", func(_origin: Vector2, radius: float) -> void: _noises.append(radius))
	_make_target()
	_check(_combat.weapon == null, "the player starts unarmed")
	_combat.target = _target
	_combat._attack()
	_check(is_equal_approx(_target.anatomy.health, 108.0) and _noises.is_empty(), "an unarmed click does nothing")


func _phase_pickup() -> void:
	var pickup: Node = _main.get_node("Pickups/SecurityPistol")
	pickup.interact()
	_check(_combat.weapon == PISTOL, "taking the pistol equips it")
	_check(_combat.loaded == PISTOL.magazine_size, "the pistol starts with a full magazine")
	_check(_player.inventory.count_of(&"pistol") == 0, "the pistol takes no bag slot")
	_check(pickup.is_queued_for_deletion(), "the pistol leaves the floor")


func _phase_fire() -> void:
	# A copy that cannot miss, so damage is exact.
	var sure: Resource = PISTOL.duplicate()
	sure.minimum_probability = 1.0
	sure.maximum_probability = 1.0
	_combat.equip(sure)
	_combat.target = _target
	_noises.clear()
	_combat._attack()
	_check(bool(_combat.last_result.get("accepted", false)), "the shot is accepted (%s)" % _combat.last_result.get("reason", ""))
	_check(_combat.loaded == PISTOL.magazine_size - 1, "a shot spends one round")
	_check(absf(108.0 - _target.anatomy.health - 27.0 * PISTOL.damage_multiplier) < 0.01, "a hit deals reduced damage")
	_check(_noises.size() == 1 and is_equal_approx(_noises[0], 256.0), "a shot is heard within 8 tiles (got %s)" % [_noises])
	_combat._attack()
	_check(_combat.loaded == PISTOL.magazine_size - 1, "no second shot during recovery")


func _phase_reload_start() -> void:
	_combat.loaded = 0
	_combat.cooldown = 0.0
	_press(KEY_R)
	_check(not _combat.is_reloading(), "no reload without spare rounds")
	_player.inventory.add(ROUNDS, 5)
	_press(KEY_R)
	_check(_combat.is_reloading(), "R starts a reload")


func _phase_reload_midway() -> void:
	_check(_combat.is_reloading() and _combat.loaded == 0, "the reload takes time")
	_check(_player.inventory.count_of(&"pistol_rounds") == 5, "rounds stay in the bag until the reload ends")
	_noises.clear()
	_combat.target = _target
	_combat._attack()
	_check(_combat.cooldown <= 0.0, "no shot while reloading")


func _phase_reload_done() -> void:
	_check(not _combat.is_reloading() and _combat.loaded == 5, "a partial reload loads 5 (got %d)" % _combat.loaded)
	_check(_player.inventory.count_of(&"pistol_rounds") == 0, "loaded rounds leave the bag")


func _finish() -> void:
	print("PASS" if _failures == 0 else "%d FAIL(s)" % _failures)
	quit(1 if _failures > 0 else 0)
