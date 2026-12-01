extends Interactable

@export var indicator_light: OmniLight3D
@export var fuse_number: int = 0

@onready var switch_sound: AudioStreamPlayer3D = $SwitchSound


func _ready() -> void:
	one_shot = true
	prompt_text = "Activar fusible %d" % fuse_number if fuse_number > 0 else "Activar fusible"
	if indicator_light:
		indicator_light.light_color = Color(1.0, 0.1, 0.1)


func _on_interact(_player) -> void:
	GameManager.register_fuse()
	switch_sound.play()
	if indicator_light:
		indicator_light.light_color = Color(0.1, 1.0, 0.2)
