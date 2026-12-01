extends Node

signal item_collected(item_id: String, collected: int, total: int)
signal all_items_collected()

const TOTAL := 5

var collected_ids: Array[String] = []


func _ready() -> void:
	reset()


func reset() -> void:
	collected_ids.clear()


func collect(item_id: String) -> bool:
	if item_id.is_empty() or item_id in collected_ids:
		return false
	if collected_ids.size() >= TOTAL:
		return false
	collected_ids.append(item_id)
	item_collected.emit(item_id, collected_ids.size(), TOTAL)
	if collected_ids.size() == TOTAL:
		all_items_collected.emit()
	return true


func count() -> int:
	return collected_ids.size()
