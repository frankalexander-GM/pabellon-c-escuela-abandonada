extends Node3D

@export_file("*.glb") var model_path: String = ""

var _player: Player = null
var _camera: Camera3D = null
var _head: Node3D = null
var _sway := Vector2.ZERO
var _bob := 0.0
var _idle := 0.0
var _prev_yaw := 0.0
var _prev_pitch := 0.0


func _ready() -> void:
	_camera = get_parent() as Camera3D
	if _camera:
		_head = _camera.get_parent() as Node3D
		if _head:
			_player = _head.get_parent() as Player
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			add_child(packed.instantiate())
	else:
		_build_arms()
	if _player:
		_prev_yaw = _player.rotation.y
	if _head:
		_prev_pitch = _head.rotation.x


func _process(delta: float) -> void:
	if _player == null or _camera == null:
		return
	visible = not _player.is_dead
	if not visible:
		return
	_idle += delta
	var yaw := _player.rotation.y
	var pitch := _head.rotation.x if _head else 0.0
	var dyaw := wrapf(yaw - _prev_yaw, -PI, PI)
	var dpitch := wrapf(pitch - _prev_pitch, -PI, PI)
	_prev_yaw = yaw
	_prev_pitch = pitch
	var target := Vector2(clampf(-dyaw * 2.2, -0.035, 0.035), clampf(dpitch * 2.2, -0.03, 0.03))
	_sway = _sway.lerp(target, minf(12.0 * delta, 1.0))
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var move := clampf(speed / 4.2, 0.0, 1.0)
	if move > 0.05:
		_bob += delta * (9.0 + 4.0 * move)
	var bob := Vector3(cos(_bob * 0.5) * 0.009, sin(_bob) * 0.012, 0.0) * move
	var breath := Vector3(0.0, sin(_idle * 1.4) * 0.0035, 0.0)
	position = Vector3(_sway.x, _sway.y, 0.0) + bob + breath
	rotation.z = _sway.x * 0.6


func _build_arms() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.55, 0.42, 0.33)
	skin.roughness = 0.9
	var sleeve := StandardMaterial3D.new()
	sleeve.albedo_color = Color(0.13, 0.15, 0.12)
	sleeve.roughness = 0.95
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.06, 0.06, 0.07)
	metal.metallic = 0.8
	metal.roughness = 0.3
	var lens := StandardMaterial3D.new()
	lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens.albedo_color = Color(1.0, 0.92, 0.75)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.9, 0.7)
	lens.emission_energy_multiplier = 3.0
	_limb(Vector3(0.36, -0.42, -0.24), Vector3(0.17, -0.15, -0.6), 0.062, sleeve)
	_limb(Vector3(0.17, -0.15, -0.6), Vector3(0.15, -0.19, -0.7), 0.045, skin)
	var hand_r := MeshInstance3D.new()
	var hand_mesh := BoxMesh.new()
	hand_mesh.size = Vector3(0.085, 0.075, 0.13)
	hand_r.mesh = hand_mesh
	hand_r.material_override = skin
	hand_r.position = Vector3(0.155, -0.185, -0.665)
	hand_r.rotation = Vector3(-0.25, 0.0, 0.0)
	hand_r.cast_shadow = 0
	add_child(hand_r)
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.032
	cyl.height = 0.24
	cyl.radial_segments = 10
	body.mesh = cyl
	body.material_override = metal
	body.position = Vector3(0.15, -0.2, -0.78)
	body.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	body.cast_shadow = 0
	add_child(body)
	var glare := MeshInstance3D.new()
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.036
	lens_mesh.height = 0.072
	glare.mesh = lens_mesh
	glare.material_override = lens
	glare.position = Vector3(0.15, -0.2, -0.9)
	glare.cast_shadow = 0
	add_child(glare)
	_limb(Vector3(-0.36, -0.42, -0.24), Vector3(-0.2, -0.17, -0.5), 0.062, sleeve)
	_limb(Vector3(-0.2, -0.17, -0.5), Vector3(-0.17, -0.2, -0.6), 0.045, skin)
	var hand_l := MeshInstance3D.new()
	var hand_mesh_l := BoxMesh.new()
	hand_mesh_l.size = Vector3(0.085, 0.075, 0.13)
	hand_l.mesh = hand_mesh_l
	hand_l.material_override = skin
	hand_l.position = Vector3(-0.165, -0.195, -0.575)
	hand_l.rotation = Vector3(-0.2, 0.15, 0.0)
	hand_l.cast_shadow = 0
	add_child(hand_l)


func _limb(from: Vector3, to: Vector3, radius: float, mat: StandardMaterial3D) -> void:
	var d := to - from
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = d.length() + radius * 2.0
	mi.mesh = cap
	mi.material_override = mat
	var q := Quaternion(Vector3.UP, d.normalized())
	mi.transform = Transform3D(Basis(q), (from + to) * 0.5)
	mi.cast_shadow = 0
	add_child(mi)
