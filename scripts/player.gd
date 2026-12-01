class_name Player
extends CharacterBody3D

@export_group("Movimiento")
@export var walk_speed: float = 2.6
@export var run_speed: float = 4.5
@export var acceleration: float = 10.0
@export var deceleration: float = 14.0
@export var mouse_sensitivity: float = 0.0022
@export var pitch_limit_degrees: float = 85.0

@export_group("Estamina")
@export var stamina_max: float = 5.0
@export var stamina_drain: float = 1.6
@export var stamina_regen: float = 1.1

@export_group("Linterna")
@export var flashlight_energy: float = 2.5
@export var flashlight_angle: float = 28.0
@export var flashlight_range: float = 18.0

@export_group("Audio")
@export var footstep_interval: float = 0.5

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var click_player: AudioStreamPlayer = $ClickPlayer
@onready var step_player: AudioStreamPlayer = $StepPlayer

var stamina: float = stamina_max
var is_running := false
var is_moving := false
var flashlight_on := true
var is_hidden := false
var current_locker: Node3D = null

var _hide_return := Transform3D()
var _hide_yaw := 0.0
var _prev_flashlight := true
var _step_timer := 0.0
var _bob_time := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	stamina = stamina_max
	_step_timer = footstep_interval
	_apply_flashlight()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if is_hidden:
			rotation.y = clampf(rotation.y - event.relative.x * mouse_sensitivity, _hide_yaw - 0.65, _hide_yaw + 0.65)
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity, -0.5, 0.5)
		else:
			rotate_y(-event.relative.x * mouse_sensitivity)
			var limit := deg_to_rad(pitch_limit_degrees)
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity, -limit, limit)
	if event.is_action_pressed("flashlight") and not is_hidden:
		toggle_flashlight()
	if event.is_action_pressed("interact"):
		try_interact()


func _physics_process(delta: float) -> void:
	if is_hidden:
		velocity = Vector3.ZERO
		_tick_headbob(delta)
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	is_moving = direction.length_squared() > 0.001

	var want_run := is_moving and Input.is_action_pressed("run") and stamina > 0.01
	if want_run:
		is_running = true
		stamina = maxf(stamina - stamina_drain * delta, 0.0)
	else:
		is_running = false
		stamina = minf(stamina + stamina_regen * delta, stamina_max)

	var target_speed := run_speed if is_running else walk_speed
	var target_velocity := direction * target_speed
	var horizontal := Vector2(velocity.x, velocity.z)
	var rate := acceleration if is_moving else deceleration
	horizontal = horizontal.move_toward(Vector2(target_velocity.x, target_velocity.z), rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

	if is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.4:
		_step_timer -= delta * (1.35 if is_running else 1.0)
		if _step_timer <= 0.0:
			_step_timer = footstep_interval
			step_player.pitch_scale = randf_range(0.92, 1.08)
			step_player.play()

	_tick_headbob(delta)


func _tick_headbob(delta: float) -> void:
	var horiz := Vector2(velocity.x, velocity.z).length()
	var amount := clampf(horiz / run_speed, 0.0, 1.0)
	if horiz > 0.25 and is_on_floor():
		_bob_time += delta * lerpf(8.0, 12.5, amount)
	var target := Vector3(sin(_bob_time) * 0.018, absf(cos(_bob_time)) * 0.024, 0.0) * amount
	camera.position = camera.position.lerp(target, minf(10.0 * delta, 1.0))


func toggle_flashlight() -> void:
	flashlight_on = not flashlight_on
	_apply_flashlight()
	if click_player:
		click_player.play()


func _apply_flashlight() -> void:
	flashlight.visible = flashlight_on
	flashlight.light_energy = flashlight_energy
	flashlight.spot_angle = flashlight_angle
	flashlight.spot_range = flashlight_range


func enter_hide(locker: Node3D, inside_xf: Transform3D, exit_xf: Transform3D) -> void:
	is_hidden = true
	current_locker = locker
	_hide_return = exit_xf
	_hide_yaw = locker.global_rotation.y
	global_position = inside_xf.origin
	rotation.y = _hide_yaw
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_prev_flashlight = flashlight_on
	flashlight_on = false
	_apply_flashlight()


func exit_hide() -> void:
	is_hidden = false
	global_position = _hide_return.origin
	rotation.y = _hide_return.basis.get_euler().y
	velocity = Vector3.ZERO
	collision_layer = 1
	collision_mask = 1
	flashlight_on = _prev_flashlight
	_apply_flashlight()
	current_locker = null


func get_interactable() -> Node:
	if interact_ray == null:
		return null
	return interact_ray.get_collider() as Node


func try_interact() -> void:
	if is_hidden:
		if current_locker != null and current_locker.has_method("interact"):
			current_locker.interact(self)
		return
	var target := get_interactable()
	if target != null and target.has_method("interact"):
		target.interact(self)
