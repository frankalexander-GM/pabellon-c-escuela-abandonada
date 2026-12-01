extends Node3D

@export var wander_radius: float = 4.0
@export var move_speed: float = 0.55
@export var max_alpha: float = 0.7

@onready var patch: MeshInstance3D = $ShadowPatch

var _home := Vector3.ZERO
var _target := Vector3.ZERO
var _wait := 0.0
var _time := 0.0
var _material: StandardMaterial3D
var _player: Node3D = null


func _ready() -> void:
	_home = global_position
	_time = randf() * TAU
	_material = (patch.material_override as StandardMaterial3D).duplicate()
	patch.material_override = _material
	_target = _pick_point()


func _physics_process(delta: float) -> void:
	_time += delta
	var flat := _target - global_position
	flat.y = 0.0
	if _wait > 0.0:
		_wait -= delta
	elif flat.length() < 0.25:
		_wait = randf_range(0.8, 2.5)
		_target = _pick_point()
	else:
		global_position += flat.normalized() * move_speed * delta
	var alpha := max_alpha * (0.55 + 0.45 * sin(_time * 1.4))
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player and global_position.distance_to(_player.global_position) < 4.5:
		alpha *= 0.2
	_material.albedo_color.a = alpha


func _pick_point() -> Vector3:
	var angle := randf() * TAU
	var dist := randf_range(0.5, wander_radius)
	return _home + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
