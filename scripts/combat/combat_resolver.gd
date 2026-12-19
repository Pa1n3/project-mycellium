extends RefCounted

const Profile = preload("res://scripts/combat/combat_profile.gd")
const Condition = preload("res://scripts/combat/character_condition.gd")
const Target = preload("res://scripts/combat/combat_target.gd")
const Region = preload("res://scripts/combat/combat_region.gd")


func accuracy(condition: Condition, profile: Profile, region: Region, distance: float, speed: float) -> Dictionary:
	var factors := {
		"base": profile.base_accuracy, "skill": condition.proficiency,
		"fear": condition.fear * 0.01 * profile.fear_penalty,
		"fatigue": condition.fatigue() * 0.01 * profile.fatigue_penalty,
		"region": region.difficulty,
		"motion": clampf(speed / 240.0, 0.0, 1.0) * profile.motion_penalty,
		"range": clampf(distance / profile.attack_range, 0.0, 1.0) * profile.distance_penalty,
	}
	var raw: float = factors.base + factors.skill - factors.fear - factors.fatigue - factors.region - factors.motion - factors.range
	factors["probability"] = clampf(raw, minf(profile.minimum_probability, profile.maximum_probability),
		maxf(profile.minimum_probability, profile.maximum_probability))
	return factors


func resolve(condition: Condition, profile: Profile, target: Target, region: Region,
		distance: float, visible: bool, clear: bool, cooldown: float, rng: RandomNumberGenerator) -> Dictionary:
	if not is_instance_valid(target) or not target.can_be_targeted() or not target.anatomy.regions.has(region):
		return {"accepted": false, "hit": false, "reason": "Target unavailable"}
	if cooldown > 0.0:
		return {"accepted": false, "hit": false, "reason": "Recovering"}
	if distance > profile.attack_range:
		return {"accepted": false, "hit": false, "reason": "Out of range"}
	if not clear:
		return {"accepted": false, "hit": false, "reason": "Attack blocked"}
	if not visible:
		return {"accepted": false, "hit": false, "reason": "Target concealed"}
	var factors := accuracy(condition, profile, region, distance, target.movement_speed())
	var hit := rng.randf() < float(factors.probability)
	var consequence := target.anatomy.apply_hit(region, condition.now(), profile.damage_multiplier) if hit else {}
	return {
		"accepted": true, "hit": hit, "region": region.id, "factors": factors,
		"consequence": consequence, "reason": ("Hit · " + region.display_name) if hit else "Miss",
		"recovery": profile.recovery_seconds * (1.0 + condition.fear * 0.01 * profile.fear_recovery),
	}
