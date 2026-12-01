extends Area3D

@export var item_id: String = "vhs_1"
@export var display_name: String = "Cinta VHS"
@export var pickup_sound: AudioStream

var collected := false

@onready var body_mesh: MeshInstance3D = $Body
@onready var label_mesh: MeshInstance3D = $Label
@onready var shape: CollisionShape3D = $CollisionShape3D
@onready var glow: OmniLight3D = $Glow
@onready var pickup_player: AudioStreamPlayer3D = $Pickup


func interact(_player: Node) -> void:
	if collected:
		return
	if not GameManager.collect(item_id):
		return
	collected = true
	collision_layer = 0
	body_mesh.visible = false
	label_mesh.visible = false
	glow.visible = false
	shape.set_deferred("disabled", true)
	if pickup_sound != null:
		pickup_player.stream = pickup_sound
		pickup_player.play()
	await get_tree().create_timer(0.8).timeout
	queue_free()
