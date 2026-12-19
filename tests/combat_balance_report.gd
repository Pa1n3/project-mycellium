extends SceneTree
## Combat Alpha C0.02 balance report.
## Run: & "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/combat_balance_report.gd
## Uses the pistol (resources/weapons/pistol.tres), with magazine and reloads but unlimited spare rounds, CombatResolver.accuracy() and Specimen 01's region resources.
## Pursuit model: straight-line approach, no walls, fear rises at the threatened rate, one shot per recovery,
## a reload when the magazine is empty.

const Weapon = preload("res://scripts/combat/weapon_definition.gd")
const Condition = preload("res://scripts/combat/character_condition.gd")
const Resolver = preload("res://scripts/combat/combat_resolver.gd")
const Anatomy = preload("res://scripts/combat/combat_anatomy.gd")
const Region = preload("res://scripts/combat/combat_region.gd")

const TRIALS := 4000
const DT := 1.0 / 60.0
const TIME_LIMIT := 15.0
const CONTACT_DISTANCE := 24.0
const CHASE_SPEED := 221.0
const LOCKED_PLAYER_SPEED := 190.0 * 0.68
const LOCK_RANGE := 365.0
const HEALTH := 108.0

var _profile: Weapon = preload("res://resources/weapons/pistol.tres")
var _resolver: Resolver = Resolver.new()
var _regions: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	_rng.seed = 2026
	var specimen: Node = (load("res://scenes/predators/specimen_01.tscn") as PackedScene).instantiate()
	for region: Region in (specimen.get_node("CombatAnatomy") as Anatomy).regions:
		_regions[region.id] = region
	specimen.free()
	_print_accuracy_table()
	_print_pursuit_table()
	quit(0)


func _condition(fear: float, fatigue: float) -> Condition:
	var condition: Condition = Condition.new()
	condition.configure(func() -> float: return fatigue, func() -> float: return 0.0,
		func() -> bool: return false, Callable())
	condition.fear = fear
	return condition


func _hit_chance(condition: Condition, region: Region, distance: float, speed: float) -> float:
	return float(_resolver.accuracy(condition, _profile, region, distance, speed).probability)


func _print_accuracy_table() -> void:
	print("== Hit chance (fatigue 0) — rows: region / target speed, cols: distance @ fear 0|50|100 ==")
	var distances: Array[float] = [40.0, 135.0, 270.0]
	for id: StringName in _regions:
		for speed: float in [0.0, CHASE_SPEED]:
			var cells := PackedStringArray()
			for distance: float in distances:
				var parts := PackedStringArray()
				for fear: float in [0.0, 50.0, 100.0]:
					var condition := _condition(fear, 0.0)
					parts.append("%2d" % roundi(_hit_chance(condition, _regions[id], distance, speed) * 100.0))
					condition.free()
				cells.append("%3dpx %s" % [int(distance), "|".join(parts)])
			print("%-10s v=%3d  %s" % [id, int(speed), "   ".join(cells)])


func _simulate(start_distance: float, start_fear: float, fatigue: float, retreat: bool, legs_first: bool) -> Dictionary:
	var anatomy: Anatomy = Anatomy.new()
	anatomy.regions.assign(_regions.values())
	anatomy.health = HEALTH
	var condition := _condition(start_fear, fatigue)
	var distance := start_distance
	var time := 0.0
	var cooldown := 0.0
	var shots := 0
	var outcome := "timeout"
	while time < TIME_LIMIT:
		var speed := CHASE_SPEED * (1.0 - anatomy.impairment(&"legs", time))
		distance += ((LOCKED_PLAYER_SPEED if retreat else 0.0) - speed) * DT
		if distance <= CONTACT_DISTANCE:
			outcome = "contact"
			break
		if distance > LOCK_RANGE:
			outcome = "escaped"
			break
		condition.fear = minf(100.0, condition.fear + condition.threatened_fear_per_second * DT)
		cooldown = maxf(0.0, cooldown - DT)
		if cooldown <= 0.0 and distance <= _profile.attack_range:
			var slowed := anatomy.impairment(&"legs", time) > 0.0
			var region: Region = _regions[&"legs"] if legs_first and not slowed else _regions[&"torso"]
			shots += 1
			if _rng.randf() < _hit_chance(condition, region, distance, speed):
				anatomy.apply_hit(region, time, _profile.damage_multiplier)
			cooldown = _profile.recovery_seconds * (1.0 + condition.fear * 0.01 * _profile.fear_recovery)
			if shots % _profile.magazine_size == 0:
				cooldown = maxf(cooldown, _profile.reload_seconds)
			if anatomy.is_defeated():
				outcome = "defeated"
				break
		time += DT
	var result := {"outcome": outcome, "shots": shots, "time": time}
	condition.free()
	anatomy.free()
	return result


func _print_pursuit_table() -> void:
	print("\n== Pursuit, %d trials each (defeat / contact / escaped-or-timeout, avg shots) ==" % TRIALS)
	for retreat: bool in [false, true]:
		for legs_first: bool in [false, true]:
			for start_distance: float in [270.0, 150.0]:
				for setup: Array in [[0.0, 0.0], [50.0, 40.0]]:
					var counts := {"defeated": 0, "contact": 0, "escaped": 0, "timeout": 0}
					var shots := 0
					for trial in range(TRIALS):
						var result := _simulate(start_distance, setup[0], setup[1], retreat, legs_first)
						counts[result.outcome] += 1
						shots += int(result.shots)
					print("%-7s %-11s start %3dpx fear %3d fatigue %2d  ->  %5.1f%% / %5.1f%% / %5.1f%%  shots %.1f" % [
						"retreat" if retreat else "stand", "legs>torso" if legs_first else "torso", int(start_distance),
						int(setup[0]), int(setup[1]), 100.0 * counts.defeated / TRIALS, 100.0 * counts.contact / TRIALS,
						100.0 * (counts.escaped + counts.timeout) / TRIALS, float(shots) / TRIALS])
