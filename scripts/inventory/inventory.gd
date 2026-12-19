extends Node
## Player bag: a fixed number of stack slots. Gear (flashlight, weapon) is not stored here; the inventory
## panel shows it separately as "Main". The owner sets `applier` so using an item stays a call down from the player.

signal changed
signal item_used(item: Item)

const Item = preload("res://scripts/inventory/item_definition.gd")

@export_range(1, 12, 1) var slot_count: int = 6

## Callable(item: Item) -> bool. Returns true when the effect applied and the item should be consumed.
var applier: Callable
var _slots: Array[Dictionary] = []


func _ready() -> void:
	_slots.resize(slot_count)
	for index in range(slot_count):
		_slots[index] = {}


func slot(index: int) -> Dictionary:
	return _slots[index] if index >= 0 and index < _slots.size() else {}


func count_of(id: StringName) -> int:
	var total := 0
	for entry in _slots:
		if not entry.is_empty() and (entry.item as Item).id == id:
			total += int(entry.count)
	return total


## Adds up to `count` items, filling existing stacks first. Returns how many did not fit.
func add(item: Item, count: int = 1) -> int:
	var remaining := count
	for entry in _slots:
		if remaining <= 0:
			break
		if not entry.is_empty() and entry.item == item and int(entry.count) < item.max_stack:
			var moved := mini(remaining, item.max_stack - int(entry.count))
			entry.count = int(entry.count) + moved
			remaining -= moved
	for index in range(_slots.size()):
		if remaining <= 0:
			break
		if _slots[index].is_empty():
			var moved := mini(remaining, item.max_stack)
			_slots[index] = {"item": item, "count": moved}
			remaining -= moved
	if remaining != count:
		changed.emit()
	return remaining


## Takes up to `count` items with this id, emptying the last stacks first. Returns how many were taken.
func remove(id: StringName, count: int) -> int:
	var taken := 0
	for index in range(_slots.size() - 1, -1, -1):
		if taken >= count:
			break
		var entry := _slots[index]
		if entry.is_empty() or (entry.item as Item).id != id:
			continue
		var moved := mini(count - taken, int(entry.count))
		taken += moved
		entry.count = int(entry.count) - moved
		if int(entry.count) <= 0:
			_slots[index] = {}
	if taken > 0:
		changed.emit()
	return taken


## Uses one item from the slot. Returns true when it was consumed.
func use_slot(index: int) -> bool:
	var entry := slot(index)
	if entry.is_empty() or not applier.is_valid() or not bool(applier.call(entry.item)):
		return false
	item_used.emit(entry.item)
	entry.count = int(entry.count) - 1
	if int(entry.count) <= 0:
		_slots[index] = {}
	changed.emit()
	return true


func clear() -> void:
	for index in range(_slots.size()):
		_slots[index] = {}
	changed.emit()
