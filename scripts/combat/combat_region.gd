extends Resource

@export var id: StringName
@export var display_name := ""
@export_range(0.0, 1.0, 0.01) var difficulty := 0.0
@export var effect: StringName
@export_range(0.0, 1.0, 0.01) var magnitude := 0.0
@export_range(0.0, 120.0, 0.1) var duration_minutes := 0.0
@export_range(0.0, 500.0, 1.0) var injury := 0.0
@export var discovery := ""
