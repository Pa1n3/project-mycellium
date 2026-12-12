extends RefCounted

const MAX_MEMORIES := 48
const LOCATION_SIZE := Vector2(72, 72)
const EXPLORED_CELL_SIZE := 36.0
const COOLDOWNS := {"sound": 0.75, "sighting": 4.0, "blocked": 8.0, "success": 4.0, "investigation": 3.0}

var half_life_minutes := 90.0
var records: Dictionary = {}
var _explored: Dictionary = {}


func visit(point: Vector2) -> void:
	var cell := _cell(point)
	if not _explored.has(cell):
		_explored[cell] = point


func explored_point(point: Vector2) -> Variant:
	return _explored.get(_cell(point))


func knows_path(path: PackedVector2Array) -> bool:
	for point in path:
		if not _explored.has(_cell(point)):
			return false
	return not path.is_empty()


func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / EXPLORED_CELL_SIZE).floor())


func record(kind: String, point: Vector2, now: float, outcome: String, identifier := "") -> bool:
	var location := Vector2i(point.snapped(LOCATION_SIZE))
	var id := "%s:%s" % [kind, str(location) if identifier.is_empty() else identifier]
	var previous: Dictionary = records.get(id, {})
	if not previous.is_empty() and float(previous.minute) + float(COOLDOWNS[kind]) > now \
			and previous.outcome == outcome:
		return false
	if previous.is_empty() and records.size() >= MAX_MEMORIES:
		var weakest := ""
		var lowest := INF
		for key in records:
			var score := strength(records[key], now)
			if score < lowest:
				weakest = key
				lowest = score
		records.erase(weakest)
	records[id] = {
		"kind": kind, "location": point, "minute": now,
		"strength": minf(6.0, strength(previous, now) + 1.0),
		"count": int(previous.get("count", 0)) + 1,
		"outcome": outcome, "identifier": identifier,
	}
	return true


func strength(entry: Dictionary, now: float) -> float:
	if entry.is_empty():
		return 0.0
	var lifetime := half_life_minutes * (2.0 if entry.kind in ["blocked", "success"] else 1.0)
	return float(entry.strength) * pow(0.5, maxf(0.0, now - float(entry.minute)) / lifetime)


func location_interest(point: Vector2, now: float) -> float:
	var score := 0.0
	for entry in records.values():
		if entry.kind in ["sound", "sighting"]:
			var distance := point.distance_to(entry.location)
			score += maxf(0.0, 1.0 - distance / 100.0) * strength(entry, now)
	return score


func route_preference(point: Vector2, now: float, doors: Array[Node]) -> float:
	var score := 0.0
	for entry in records.values():
		var proximity := maxf(0.0, 1.0 - point.distance_to(entry.location) / 115.0)
		if entry.kind == "success":
			score += proximity * strength(entry, now) * 0.65
		elif entry.kind == "blocked":
			var penalty := 1.0
			for door in doors:
				if str(door.name) == entry.identifier and door.is_open:
					penalty = 0.14
					break
			score -= proximity * strength(entry, now) * penalty
	return score


func debug_summary(now: float) -> String:
	var entries := records.values()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.minute > b.minute)
	var recent := PackedStringArray()
	var blocked := PackedStringArray()
	var interest := "—"
	var strongest := 0.0
	for entry in entries:
		var value := strength(entry, now)
		if recent.size() < 3:
			recent.append("%s %.1f" % [entry.kind, value])
		if entry.kind == "blocked":
			blocked.append("%s ×%d" % [entry.identifier, entry.count])
		if entry.kind in ["sound", "sighting"] and value > strongest:
			strongest = value
			interest = "%s (%.1f)" % [Vector2i(entry.location), value]
	return "Memory: %s\nBlocked: %s   Interest: %s" % [
		", ".join(recent) if not recent.is_empty() else "—",
		", ".join(blocked) if not blocked.is_empty() else "—", interest]
