class_name ExitDoor
extends Interactable

signal escaped

var powered := false

@onready var lights_root: Node3D = $Lights


func _ready() -> void:
	one_shot = true
	prompt_text = "Abrir puerta"
	_set_lights(Color(1.0, 0.1, 0.1))
	GameManager.all_fuses_active.connect(_on_all_fuses_active)
	if GameManager.fuses_active >= GameManager.TOTAL_FUSES:
		_on_all_fuses_active()


func can_interact() -> bool:
	return powered and not used


func _on_interact(_player) -> void:
	escaped.emit()


func _on_all_fuses_active() -> void:
	powered = true
	_set_lights(Color(0.1, 1.0, 0.2))


func _set_lights(color: Color) -> void:
	for child in lights_root.get_children():
		if child is OmniLight3D:
			(child as OmniLight3D).light_color = color
