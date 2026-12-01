extends Monster

@export_group("Estatua")
@export var creep_speed: float = 1.25
@export var hunt_speed: float = 4.2
@export var wake_distance: float = 16.0
@export var beam_drain_per_second: float = 1.5

var _frozen := false
var _hunt_announced := false


func _ready() -> void:
	super._ready()
	aura_light.light_color = Color(0.85, 0.9, 1.0)
	_add_wings()


func _horror_tint() -> Color:
	return Color(0.75, 0.78, 0.82, 0.45)


func _eye_color() -> Color:
	return Color(0.9, 0.95, 1.0)


func _add_wings() -> void:
	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color(0.78, 0.8, 0.84, 0.9)
	wing_mat.roughness = 1.0
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wing_mesh := QuadMesh.new()
	wing_mesh.size = Vector2(0.9, 1.7)
	for side in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		wing.mesh = wing_mesh
		wing.material_override = wing_mat
		wing.position = Vector3(side * 0.42, model_height * 0.68, 0.18)
		wing.rotation = Vector3(0.0, side * deg_to_rad(28.0), side * deg_to_rad(18.0))
		wing.cast_shadow = 0
		visual.add_child(wing)


func _custom_think(delta: float, _sees: bool) -> bool:
	if player == null:
		return false
	if _is_lit_by_flashlight():
		_frozen = true
		velocity.x = 0.0
		velocity.z = 0.0
		state = State.SEARCH
		agent.target_position = global_position
		player.add_battery_drain(delta * beam_drain_per_second)
		return true
	_frozen = false
	if player.hidden:
		state = State.SEARCH
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return true
	var flat := player.global_position - global_position
	flat.y = 0.0
	var d := flat.length()
	if player.battery_ratio <= 0.003:
		if not _hunt_announced:
			_hunt_announced = true
			spotted.emit(monster_name)
		state = State.CHASE
		agent.target_position = player.global_position
		_move_toward_target(hunt_speed, delta)
		if _lunge_cd <= 0.0 and d <= lunge_range:
			_enter_lunge()
		return true
	_hunt_announced = false
	if d <= wake_distance:
		state = State.CHASE
		agent.target_position = player.global_position
		_move_toward_target(creep_speed, delta)
		return true
	state = State.SEARCH
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	return true


func _can_kill() -> bool:
	return not _frozen


func _animate(delta: float) -> void:
	if _frozen:
		_play("idle")
		return
	if state == State.CHASE or state == State.LUNGE or state == State.ATTACK:
		super._animate(delta)
		return
	_play("idle")
