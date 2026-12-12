extends RefCounted

const MESSAGES := {
	"blocked": ["A faint scratching sound disturbed your sleep.", "You heard scratching several times."],
	"footsteps": ["You heard footsteps outside.", "You heard footsteps outside several times."],
	"retreat": ["Something seemed to retreat into the corridor.", "You heard movement retreat several times."],
	"approach": ["Something approached the shelter entrance.", "Something approached the shelter entrance several times."],
}

var events: Array[Dictionary] = []


func record(kind: String, position: Vector2, intensity: float, minute: float, perceived: bool) -> void:
	events.append({
		"type": kind,
		"minute": minute,
		"location": position.snapped(Vector2(36, 36)),
		"intensity": intensity,
		"perceived": perceived,
	})


func summary() -> String:
	var counts := {}
	for event in events:
		if event.perceived:
			counts[event.type] = counts.get(event.type, 0) + 1
	var lines := PackedStringArray()
	for kind in MESSAGES:
		if not counts.has(kind) or (kind == "approach" and counts.has("footsteps")):
			continue
		lines.append(MESSAGES[kind][1 if counts[kind] > 1 else 0])
		if lines.size() == 3:
			break
	return "Your sleep was undisturbed." if lines.is_empty() else "\n".join(lines)
