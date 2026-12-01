class_name Player
extends CharacterBody3D

@export_group("Movimiento")
@export var walk_speed: float = 2.5
@export var run_speed: float = 4.2
@export var crouch_speed: float = 1.2
@export var acceleration: float = 12.0
@export var mouse_sensitivity: float = 0.0025
@export var max_pitch_degrees: float = 80.0

@export_group("Linterna")
@export var battery_max_seconds: float = 180.0
@export var flashlight_energy: float = 6.0
@export var recharge_ratio_per_second: float = 0.30
@export var crouch_head_drop: float = 0.6

@export_group("Audio")
@export var footstep_interval: float = 0.5
@export var heartbeat_range: float = 12.0

const FOOTSTEP_PATHS := [
	"res://assets/audio/footsteps/footstep_1.wav",
	"res://assets/audio/footsteps/footstep_2.wav",
	"res://assets/audio/footsteps/footstep_3.wav",
	"res://assets/audio/footsteps/footstep_4.wav",
]

var battery_ratio: float:
	get:
		return _battery_left / battery_max_seconds

var is_running := false
var is_crouching := false
var is_recharging := false
var is_dead := false
var flashlight_on := false
var hidden := false
var hiding_spot: Node3D = null
var current_interactable: Interactable = null

var _death_point: Node3D = null
var _death_timer := 0.0

var _battery_left: float
var _drain_extra := 0.0
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
var _head_stand_y: float
var _exit_origin: Vector3
var _footstep_streams: Array[AudioStream] = []
var _footstep_timer := 0.0
var _shake_time := 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var footsteps_player: AudioStreamPlayer3D = $FootstepsPlayer
@onready var flashlight_click: AudioStreamPlayer = $FlashlightClick
@onready var heartbeat_player: AudioStreamPlayer = $HeartbeatPlayer
@onready var recharge_sound: AudioStreamPlayer = $RechargeSound
@onready var blood_burst_particles: CPUParticles3D = $BloodBurst


func _ready() -> void:
	_battery_left = battery_max_seconds
	_head_stand_y = head.position.y
	flashlight.light_energy = flashlight_energy
	flashlight.visible = false
	interaction_ray.add_exception(self)
	add_to_group("player")
	_load_footsteps()
	_setup_heartbeat()
	_loop_stream(recharge_sound)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity, deg_to_rad(-max_pitch_degrees), deg_to_rad(max_pitch_degrees))
		return
	if event.is_action_pressed("flashlight"):
		_toggle_flashlight()
		return
	if event.is_action_pressed("interact"):
		if hidden:
			exit_hiding()
		elif current_interactable and current_interactable.can_interact():
			current_interactable.interact(self)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector3.ZERO
		return
	if hidden:
		velocity = Vector3.ZERO
		current_interactable = null
		return
	interaction_ray.force_raycast_update()
	current_interactable = interaction_ray.get_collider() as Interactable
	if not is_on_floor():
		velocity.y -= _gravity * delta
	is_crouching = Input.is_action_pressed("crouch")
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	is_running = (Input.is_action_pressed("run") and not is_crouching and direction != Vector3.ZERO and is_on_floor())
	var speed := walk_speed
	if is_crouching:
		speed = crouch_speed
	elif is_running:
		speed = run_speed
	var target := direction * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)
	move_and_slide()
	_update_footsteps(delta)
	var target_head_y := _head_stand_y - (crouch_head_drop if is_crouching else 0.0)
	head.position.y = lerpf(head.position.y, target_head_y, 10.0 * delta)


func _process(delta: float) -> void:
	if is_dead:
		_update_death_camera(delta)
		return
	_update_heartbeat()
	_update_shake(delta)
	_update_recharge(delta)
	if not flashlight_on:
		_drain_extra = 0.0
		return
	_battery_left = maxf(_battery_left - delta - _drain_extra, 0.0)
	_drain_extra = 0.0
	if _battery_left <= 0.0:
		_set_flashlight(false)


func add_battery_drain(seconds: float) -> void:
	_drain_extra += seconds


func refill_battery() -> void:
	_battery_left = battery_max_seconds


func _update_recharge(delta: float) -> void:
	var wants := Input.is_action_pressed("recharge")
	is_recharging = wants and not hidden and battery_ratio < 1.0
	if is_recharging:
		if flashlight_on:
			_set_flashlight(false)
		_battery_left = minf(_battery_left + battery_max_seconds * recharge_ratio_per_second * delta, battery_max_seconds)
		if not recharge_sound.playing:
			recharge_sound.play()
	elif recharge_sound.playing:
		recharge_sound.stop()


func _update_shake(delta: float) -> void:
	var danger := 0.0
	for node in get_tree().get_nodes_in_group("monster"):
		var monster := node as Monster
		if monster.state == Monster.State.CHASE or monster.state == Monster.State.LUNGE:
			var d := global_position.distance_to(monster.global_position)
			var weight := 1.6 if monster.state == Monster.State.LUNGE else 1.0
			danger = maxf(danger, clampf(1.0 - d / 9.0, 0.0, 1.0) * weight)
	if danger > 0.0 and not hidden:
		_shake_time += delta * (6.0 + danger * 8.0)
		camera.position = Vector3(sin(_shake_time * 1.7), cos(_shake_time * 2.3), 0.0) * 0.012 * danger
	else:
		camera.position = camera.position.lerp(Vector3.ZERO, 8.0 * delta)


func blood_burst() -> void:
	blood_burst_particles.emitting = false
	blood_burst_particles.restart()
	blood_burst_particles.emitting = true


func begin_death(monster: Monster) -> void:
	if is_dead:
		return
	is_dead = true
	_death_timer = 0.0
	_death_point = monster.get_node_or_null("JumpscareCamPoint") as Node3D
	velocity = Vector3.ZERO
	is_running = false
	is_recharging = false
	current_interactable = null
	heartbeat_player.stop()
	recharge_sound.stop()
	_set_flashlight(false)
	camera.position = Vector3.ZERO
	if _death_point:
		camera.global_transform = _death_point.global_transform
	blood_burst()


func _update_death_camera(delta: float) -> void:
	_death_timer += delta
	if _death_point == null or _death_timer > 1.5:
		return
	camera.global_transform = _death_point.global_transform
	var amp := lerpf(0.02, 0.085, clampf(_death_timer / 1.2, 0.0, 1.0))
	camera.global_position += Vector3(randf_range(-amp, amp), randf_range(-amp, amp), randf_range(-amp * 0.4, amp * 0.4))
	camera.rotate_object_local(Vector3.RIGHT, randf_range(-0.05, 0.05))
	camera.rotate_object_local(Vector3.UP, randf_range(-0.05, 0.05))


func _update_footsteps(delta: float) -> void:
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5 and is_on_floor()
	if not moving:
		_footstep_timer = 0.0
		return
	_footstep_timer -= delta
	if _footstep_timer > 0.0:
		return
	_footstep_timer = footstep_interval * (0.6 if is_running else 1.0)
	if _footstep_streams.is_empty():
		return
	footsteps_player.stream = _footstep_streams[randi() % _footstep_streams.size()]
	footsteps_player.volume_db = -8.0 if is_crouching else 0.0
	footsteps_player.play()


func _load_footsteps() -> void:
	for path in FOOTSTEP_PATHS:
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream:
				_footstep_streams.append(stream)


func _setup_heartbeat() -> void:
	_loop_stream(heartbeat_player)


func _loop_stream(player_node: AudioStreamPlayer) -> void:
	var wav := player_node.stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2


func _update_heartbeat() -> void:
	var distance := _nearest_monster_distance()
	if distance == INF:
		return
	if not hidden and distance < heartbeat_range:
		heartbeat_player.volume_db = lerpf(-8.0, -26.0, clampf(distance / heartbeat_range, 0.0, 1.0))
		if not heartbeat_player.playing:
			heartbeat_player.play()
	elif heartbeat_player.playing:
		heartbeat_player.stop()


func _nearest_monster_distance() -> float:
	var best := INF
	for node in get_tree().get_nodes_in_group("monster"):
		var d := global_position.distance_to((node as Node3D).global_position)
		if d < best:
			best = d
	return best


func _toggle_flashlight() -> void:
	if hidden or is_recharging:
		return
	if not flashlight_on and _battery_left <= 0.0:
		return
	_set_flashlight(not flashlight_on)


func _set_flashlight(on: bool) -> void:
	flashlight_on = on
	flashlight.visible = on
	flashlight_click.play()


func enter_hiding(spot: Node3D, hide_xform: Transform3D, exit_xform: Transform3D) -> void:
	hidden = true
	hiding_spot = spot
	_exit_origin = exit_xform.origin
	velocity = Vector3.ZERO
	is_running = false
	is_crouching = false
	_set_flashlight(false)
	global_position = hide_xform.origin
	collision_shape.set_deferred("disabled", true)


func exit_hiding() -> void:
	if hiding_spot and hiding_spot.has_method("play_door_sound"):
		hiding_spot.play_door_sound()
	hidden = false
	hiding_spot = null
	global_position = _exit_origin
	collision_shape.set_deferred("disabled", false)
