class_name Monster
extends CharacterBody3D

signal caught_player(monster_name: String)
signal spotted(monster_name: String)

enum State { PATROL, SEARCH, CHASE, LUNGE, ATTACK }

@export_group("Movimiento")
@export var patrol_speed: float = 1.5
@export var chase_speed: float = 3.6
@export var wait_at_point: float = 1.5

@export_group("Abalanzarse")
@export var lunge_range: float = 5.0
@export var lunge_speed: float = 8.0
@export var lunge_upward: float = 2.8
@export var lunge_cooldown: float = 3.5

@export_group("Identidad")
@export var monster_name: String = "El Curador"

@export_group("Deteccion")
@export var sight_range: float = 10.0
@export var flashlight_sight_range: float = 16.0
@export var sight_angle_degrees: float = 70.0
@export var noise_range: float = 8.0
@export var kill_distance: float = 1.4
@export var lost_sight_time: float = 4.0
@export var search_look_time: float = 3.0

@export_group("Referencias")
@export var player: Player
@export var patrol_root: Node3D

@export_group("Modelo")
@export_file("*.glb") var model_path: String = ""
@export var model_height: float = 1.95
@export var model_yaw_degrees: float = 0.0

var state: State = State.PATROL

var _patrol_points: Array[Vector3] = []
var _patrol_index := 0
var _wait_timer := 0.0
var _search_timer := 0.0
var _lost_timer := 0.0
var _last_known := Vector3.ZERO
var _attack_emitted := false
var _bob_time := 0.0
var _lunge_timer := 0.0
var _lunge_cd := 0.0
var _current_anim := ""
var _has_real_animations := false
var _model_anim: AnimationPlayer = null
var _anim_map := {}
var _step_timer := 0.0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))

const STEP_INTERVAL := 0.55
const ANIM_KEYWORDS := {
	"walk": ["walk", "crawl", "shamble"],
	"run": ["run", "running", "sprint", "jog"],
	"idle": ["idle", "breath"],
	"attack": ["attack", "punch", "scream", "hit", "slash", "swing", "bite", "claw"],
}

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var sight_ray: RayCast3D = $SightRay
@onready var visual: Node3D = $Visual
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var growl_player: AudioStreamPlayer3D = $GrowlPlayer
@onready var step_player: AudioStreamPlayer3D = $StepPlayer
@onready var scream_player: AudioStreamPlayer3D = $ScreamPlayer
@onready var aura_light: OmniLight3D = $AuraLight


func _ready() -> void:
	sight_ray.add_exception(self)
	add_to_group("monster")
	_has_real_animations = anim_player.has_animation("walk") and anim_player.has_animation("run")
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if patrol_root:
		for child in patrol_root.get_children():
			if child is Node3D:
				_patrol_points.append((child as Node3D).global_position)
	if not _patrol_points.is_empty():
		agent.target_position = _patrol_points[0]
	_setup_model()
	var growl_wav := growl_player.stream as AudioStreamWAV
	if growl_wav:
		growl_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		growl_wav.loop_begin = 0
		growl_wav.loop_end = growl_wav.data.size() / 2
	growl_player.play()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	_lunge_cd = maxf(_lunge_cd - delta, 0.0)

	var sees := _can_see_player()
	if sees and player:
		_last_known = player.global_position

	if state != State.ATTACK and _can_kill() and player and not player.hidden:
		var flat := player.global_position - global_position
		flat.y = 0.0
		var reach := kill_distance + (0.8 if state == State.LUNGE else 0.0)
		if flat.length() <= reach:
			_enter_attack()

	if state == State.LUNGE:
		_tick_lunge(delta)
	elif state == State.ATTACK:
		_tick_attack(delta)
	elif not _custom_think(delta, sees):
		match state:
			State.PATROL:
				_tick_patrol(delta, sees)
			State.SEARCH:
				_tick_search(delta, sees)
			State.CHASE:
				_tick_chase(delta, sees)

	move_and_slide()
	_update_audio(delta)
	_animate(delta)


func _custom_think(_delta: float, _sees: bool) -> bool:
	return false


func _can_kill() -> bool:
	return true


func _is_lit_by_flashlight(angle_deg: float = 16.0, beam_len: float = 20.0) -> bool:
	if player == null or not player.flashlight_on or player.battery_ratio <= 0.0:
		return false
	var cam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return false
	var chest := global_position + Vector3.UP * model_height * 0.6
	var to := chest - cam.global_position
	var dist := to.length()
	if dist > beam_len or dist < 0.01:
		return false
	var forward := -cam.global_transform.basis.z
	if rad_to_deg(forward.angle_to(to / dist)) > angle_deg:
		return false
	var params := PhysicsRayQueryParameters3D.create(cam.global_position, chest, 1)
	params.exclude = [get_rid(), player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(params)
	return hit.is_empty() or hit["collider"] == player


func _update_audio(delta: float) -> void:
	var hunting := state == State.CHASE or state == State.LUNGE
	growl_player.volume_db = -4.0 if hunting else -16.0
	var aura_target := 1.8 if hunting or state == State.ATTACK else 0.0
	aura_light.light_energy = move_toward(aura_light.light_energy, aura_target, 5.0 * delta)
	var moving := Vector2(velocity.x, velocity.z).length() > 0.2 and is_on_floor()
	if not moving:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	_step_timer = STEP_INTERVAL * (0.7 if state == State.CHASE else 1.0)
	step_player.play()


func _tick_patrol(delta: float, sees: bool) -> void:
	if sees:
		_enter_chase()
		return
	if _heard_player():
		_enter_search(player.global_position)
		return
	_move_toward_target(patrol_speed, delta)
	if agent.is_navigation_finished():
		_wait_timer += delta
		if _wait_timer >= wait_at_point and not _patrol_points.is_empty():
			_wait_timer = 0.0
			_patrol_index = (_patrol_index + 1) % _patrol_points.size()
			agent.target_position = _patrol_points[_patrol_index]


func _tick_search(delta: float, sees: bool) -> void:
	if sees:
		_enter_chase()
		return
	if _heard_player():
		_last_known = player.global_position
		agent.target_position = _last_known
		_search_timer = 0.0
	_move_toward_target(patrol_speed, delta)
	if agent.is_navigation_finished():
		rotate_y(delta * 1.5)
		_search_timer += delta
		if _search_timer >= search_look_time:
			_search_timer = 0.0
			state = State.PATROL
			if not _patrol_points.is_empty():
				_patrol_index = _nearest_patrol_index()
				agent.target_position = _patrol_points[_patrol_index]


func _tick_chase(delta: float, sees: bool) -> void:
	if sees and player:
		_lost_timer = 0.0
		agent.target_position = player.global_position
		if _lunge_cd <= 0.0:
			var flat := player.global_position - global_position
			flat.y = 0.0
			if flat.length() <= lunge_range:
				_enter_lunge()
				return
	else:
		_lost_timer += delta
		if _lost_timer >= lost_sight_time:
			_enter_search(_last_known)
			return
	_move_toward_target(chase_speed, delta)


func _enter_lunge() -> void:
	state = State.LUNGE
	_lunge_timer = 0.0
	_lunge_cd = lunge_cooldown
	agent.target_position = global_position
	if player:
		var to := player.global_position - global_position
		to.y = 0.0
		var dir := -global_transform.basis.z
		if to.length_squared() > 0.0001:
			dir = to.normalized()
		velocity = dir * lunge_speed
		velocity.y = lunge_upward
		rotation.y = atan2(-dir.x, -dir.z)
	_play("attack")
	scream_player.play()


func _tick_lunge(delta: float) -> void:
	_lunge_timer += delta
	if player:
		var to := player.global_position - global_position
		to.y = 0.0
		if to.length_squared() > 0.0001:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 12.0 * delta)
	var landed := is_on_floor() and _lunge_timer > 0.15
	if landed or _lunge_timer > 1.1:
		_lunge_cd = lunge_cooldown
		state = State.CHASE
		_lost_timer = 0.0


func _tick_attack(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if player and not _attack_emitted:
		var to := player.global_position - global_position
		if to.length_squared() > 0.0001:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 10.0 * delta)
	if not _attack_emitted:
		_attack_emitted = true
		_slam_into_face()
		_play("attack")
		scream_player.play()
		_start_jumpscare()
		caught_player.emit(monster_name)


func _slam_into_face() -> void:
	if player == null:
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null:
		return
	var forward := -cam.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = -global_transform.basis.z
	forward = forward.normalized()
	var face_point := cam.global_position + forward * 1.05
	global_position = Vector3(face_point.x, face_point.y - model_height * 0.8, face_point.z)
	var to := cam.global_position - global_position
	rotation.y = atan2(-to.x, -to.z)
	visual.rotation.x = -0.35
	aura_light.light_energy = 2.6


func _start_jumpscare() -> void:
	var light := get_node_or_null("JumpscareLight") as SpotLight3D
	if light:
		light.visible = true
		light.light_energy = 6.0
	var point := get_node_or_null("JumpscareCamPoint") as Marker3D
	if point:
		var head := global_position + Vector3.UP * model_height * 0.8
		var forward := -global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.0001:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		point.global_position = head + forward * 0.9
		point.look_at(head, Vector3.UP)
	scream_player.volume_db = 10.0
	scream_player.unit_size = 40.0
	var ap := _model_anim if _model_anim else anim_player
	if ap:
		ap.speed_scale = 1.3


func menu_play(anim_name: String, speed: float = 1.0) -> void:
	_play(anim_name)
	var ap := _model_anim if _model_anim else anim_player
	if ap:
		ap.speed_scale = speed


func _enter_chase() -> void:
	if state != State.CHASE:
		spotted.emit(monster_name)
	state = State.CHASE
	_lost_timer = 0.0


func _enter_search(pos: Vector3) -> void:
	state = State.SEARCH
	_last_known = pos
	agent.target_position = pos
	_search_timer = 0.0


func _enter_attack() -> void:
	if state == State.ATTACK:
		return
	state = State.ATTACK
	agent.target_position = global_position
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0


func _can_see_player() -> bool:
	if player == null or player.hidden:
		return false
	var eye := global_position + Vector3.UP * 1.7
	var target := player.global_position + Vector3.UP * 1.2
	var to := target - eye
	var sight := flashlight_sight_range if player.flashlight_on else sight_range
	if to.length() > sight:
		return false
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length_squared() > 0.0001:
		var forward := -global_transform.basis.z
		if rad_to_deg(forward.angle_to(flat.normalized())) > sight_angle_degrees * 0.5:
			return false
	sight_ray.target_position = sight_ray.to_local(target)
	sight_ray.force_raycast_update()
	return sight_ray.is_colliding() and sight_ray.get_collider() == player


func _heard_player() -> bool:
	return (
		player != null
		and not player.hidden
		and player.is_running
		and global_position.distance_to(player.global_position) <= noise_range
	)


func _move_toward_target(speed: float, delta: float) -> void:
	if agent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return
	var next := agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)


func _nearest_patrol_index() -> int:
	var best := 0
	var best_dist := INF
	for i in _patrol_points.size():
		var d := global_position.distance_squared_to(_patrol_points[i])
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _setup_model() -> void:
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	inst.rotation_degrees.y = model_yaw_degrees
	visual.add_child(inst)
	for child in visual.get_children():
		if child != inst and child is Node3D:
			(child as Node3D).visible = false
	_fit_model(inst)
	_uglify_model(inst)
	_model_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _model_anim:
		_anim_map = _build_anim_map(_model_anim)
		for key in ["walk", "run", "idle"]:
			if _anim_map.has(key):
				var anim := _model_anim.get_animation(_anim_map[key])
				if anim:
					anim.loop_mode = Animation.LOOP_LINEAR


func _horror_tint() -> Color:
	return Color(0.30, 0.02, 0.02, 0.42)


func _eye_color() -> Color:
	return Color(1.0, 0.06, 0.02)


func _uglify_model(root: Node3D) -> void:
	var overlay := StandardMaterial3D.new()
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = _horror_tint()
	overlay.roughness = 0.95
	for node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = overlay
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.02, 0.0, 0.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = _eye_color()
	eye_mat.emission_energy_multiplier = 5.0
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = model_height * 0.018
	eye_mesh.height = eye_mesh.radius * 2.0
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.position = Vector3(side * model_height * 0.045, model_height * 0.86, -model_height * 0.075)
		eye.cast_shadow = 0
		visual.add_child(eye)


func _fit_model(root: Node3D) -> void:
	var bounds := _mesh_bounds(root)
	if bounds.size.y < 0.3 or bounds.size.y > 20.0:
		var bone_bounds := _skeleton_bounds(root)
		if bone_bounds.size.y > 0.001:
			bounds = bone_bounds
	if bounds.size.y <= 0.001:
		return
	var s := model_height / bounds.size.y
	root.scale = Vector3(s, s, s)
	var center := bounds.get_center()
	root.position = Vector3(-center.x * s, -bounds.position.y * s, -center.z * s)


func _mesh_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var has := false
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var box := _mesh_aabb_in(child as MeshInstance3D, root)
		bounds = box if not has else bounds.merge(box)
		has = true
	return bounds if has else AABB()


func _skeleton_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var has := false
	for node in root.find_children("*", "Skeleton3D", true, false):
		var skel := node as Skeleton3D
		var xform := skel.transform
		var parent := skel.get_parent()
		while parent and parent != root:
			if parent is Node3D:
				xform = (parent as Node3D).transform * xform
			parent = parent.get_parent()
		for i in skel.get_bone_count():
			var point := xform * skel.get_bone_global_pose(i).origin
			var box := AABB(point - Vector3.ONE * 0.05, Vector3.ONE * 0.1)
			bounds = box if not has else bounds.merge(box)
			has = true
	return bounds if has else AABB()


func _mesh_aabb_in(mesh_node: MeshInstance3D, root: Node3D) -> AABB:
	var xform := mesh_node.transform
	var parent := mesh_node.get_parent()
	while parent and parent != root:
		if parent is Node3D:
			xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform * mesh_node.get_aabb()


func _build_anim_map(ap: AnimationPlayer) -> Dictionary:
	var leaves := {}
	for anim_name in ap.get_animation_list():
		var parts := String(anim_name).to_lower().split("|")
		leaves[anim_name] = parts[parts.size() - 1]
	var mapping := {}
	for key in ANIM_KEYWORDS:
		for cand in ANIM_KEYWORDS[key]:
			var found := ""
			for anim_name in leaves:
				if leaves[anim_name] == cand:
					found = anim_name
					break
			if found == "":
				for anim_name in leaves:
					if String(leaves[anim_name]).begins_with(cand):
						found = anim_name
						break
			if found != "":
				mapping[key] = found
				break
	return mapping


func _play(anim_name: String) -> void:
	if anim_name == _current_anim:
		return
	var ap := _model_anim if _model_anim else anim_player
	if ap == null:
		return
	var real := String(_anim_map.get(anim_name, anim_name))
	if not ap.has_animation(real):
		return
	_current_anim = anim_name
	ap.play(real)


func _animate(delta: float) -> void:
	if _model_anim:
		match state:
			State.PATROL:
				_play("walk")
			State.SEARCH:
				_play("idle")
			State.CHASE:
				_play("run")
			State.LUNGE:
				_play("attack")
			State.ATTACK:
				_play("attack")
		return
	if _has_real_animations:
		match state:
			State.PATROL:
				_play("walk")
			State.SEARCH:
				_play("idle")
			State.CHASE:
				_play("run")
			State.LUNGE:
				_play("run")
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.1
	var freq := 12.0 if state == State.CHASE else 6.0
	if moving:
		_bob_time += delta * freq
	visual.position.y = sin(_bob_time) * (0.06 if moving else 0.0)
	visual.rotation.z = sin(_bob_time * 0.5) * 0.04
