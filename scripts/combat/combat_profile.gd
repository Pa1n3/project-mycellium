extends Resource

@export_range(0.05, 1.0, 0.01) var base_accuracy := 0.91
@export_range(10.0, 800.0, 1.0) var attack_range := 270.0
@export_range(0.1, 8.0, 0.05) var recovery_seconds := 0.35
## Scales the injury of the region that is hit.
@export_range(0.0, 5.0, 0.01) var damage_multiplier := 1.0
@export_range(0.0, 2.0, 0.01) var fear_recovery := 0.22
@export_range(0.0, 1.0, 0.01) var fear_penalty := 0.29
@export_range(0.0, 1.0, 0.01) var fatigue_penalty := 0.24
@export_range(0.0, 1.0, 0.01) var motion_penalty := 0.18
@export_range(0.0, 1.0, 0.01) var distance_penalty := 0.28
@export_range(0.0, 1.0, 0.01) var minimum_probability := 0.07
@export_range(0.0, 1.0, 0.01) var maximum_probability := 0.93
