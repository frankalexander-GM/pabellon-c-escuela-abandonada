extends Interactable

@onready var hide_point: Marker3D = $HidePoint
@onready var exit_point: Marker3D = $ExitPoint
@onready var door_sound: AudioStreamPlayer3D = $DoorSound


func _ready() -> void:
	prompt_text = "Esconderse"


func _on_interact(player) -> void:
	door_sound.play()
	player.enter_hiding(self, hide_point.global_transform, exit_point.global_transform)


func play_door_sound() -> void:
	door_sound.play()
