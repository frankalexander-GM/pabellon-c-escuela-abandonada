class_name Interactable
extends StaticBody3D

@export var prompt_text: String = "Interactuar"
@export var one_shot := false

var used := false


func can_interact() -> bool:
	return not (one_shot and used)


func interact(player) -> void:
	if not can_interact():
		return
	if one_shot:
		used = true
	_on_interact(player)


func _on_interact(_player) -> void:
	pass
