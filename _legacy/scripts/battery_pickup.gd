extends Interactable

@onready var body_mesh: MeshInstance3D = $MeshInstance3D
@onready var cap_mesh: MeshInstance3D = $Cap
@onready var led: OmniLight3D = $LED
@onready var shape: CollisionShape3D = $CollisionShape3D
@onready var pickup_sound: AudioStreamPlayer3D = $PickupSound

var _pulse := 0.0


func _ready() -> void:
	prompt_text = "Recoger batería"
	one_shot = true


func _process(delta: float) -> void:
	if used:
		return
	_pulse += delta
	led.light_energy = 0.9 + 0.5 * sin(_pulse * 4.0)


func _on_interact(player) -> void:
	player.refill_battery()
	pickup_sound.play()
	body_mesh.visible = false
	cap_mesh.visible = false
	led.visible = false
	shape.set_deferred("disabled", true)
