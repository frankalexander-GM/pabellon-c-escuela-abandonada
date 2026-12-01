extends Monster

@export_group("Acecho")
@export var roam_speed: float = 1.1
@export var stalk_speed: float = 2.6
@export var hunt_speed: float = 4.6
@export var hear_range_running: float = 18.0
@export var hear_range_walking: float = 9.0
@export var beam_angle_degrees: float = 16.0
@export var beam_range: float = 20.0
@export var hide_duration: float = 7.0
@export var lose_track_time: float = 4.0

var _hide_timer := 0.0
var _stalk_timer := 0.0
var _hunting := false
var _hunt_announced := false

@onready var breath_player: AudioStreamPlayer3D = $BreathPlayer
@onready var ground_shadow: MeshInstance3D = $GroundShadow


func _ready() -> void:
	super._ready()
	var wav := breath_player.stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
	breath_player.play()


func _custom_think(delta: float, sees: bool) -> bool:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _hide_timer <= 0.0:
			_reappear()
		return true
	if player == null:
		return false

	_hunting = player.battery_ratio <= 0.003
	if not _hunting and _is_lit_by_flashlight(beam_angle_degrees, beam_range):
		_start_hiding()
		return true

	if _hunting:
		if not _hunt_announced:
			_hunt_announced = true
			spotted.emit(monster_name)
		state = State.CHASE
		agent.target_position = player.global_position
		_move_toward_target(hunt_speed, delta)
		if _lunge_cd <= 0.0:
			var flat := player.global_position - global_position
			flat.y = 0.0
			if flat.length() <= lunge_range:
				_enter_lunge()
		return true

	_hunt_announced = false
	if _hears_player(sees):
		_stalk_timer = lose_track_time
		agent.target_position = player.global_position
	if _stalk_timer > 0.0:
		_stalk_timer -= delta
		state = State.SEARCH
		_move_toward_target(stalk_speed, delta)
		return true

	_roam(delta)
	return true


func _roam(delta: float) -> void:
	state = State.PATROL
	if _patrol_points.is_empty():
		return
	if agent.is_navigation_finished():
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		_wait_timer += delta
		if _wait_timer >= wait_at_point:
			_wait_timer = 0.0
			agent.target_position = _patrol_points[randi() % _patrol_points.size()]
		return
	_move_toward_target(roam_speed, delta)


func _hears_player(sees: bool) -> bool:
	if player == null or player.hidden:
		return false
	if sees:
		return true
	var d := global_position.distance_to(player.global_position)
	var limit := hear_range_running if player.is_running else hear_range_walking
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.4
	return moving and d <= limit


func _start_hiding() -> void:
	_hide_timer = hide_duration
	velocity = Vector3.ZERO
	_stalk_timer = 0.0
	state = State.SEARCH
	agent.target_position = global_position
	visual.visible = false
	ground_shadow.visible = false
	aura_light.visible = false
	if _patrol_points.is_empty():
		return
	var far := _patrol_points[0]
	var best := -1.0
	for p in _patrol_points:
		var d := p.distance_squared_to(player.global_position)
		if d > best:
			best = d
			far = p
	global_position = far


func _reappear() -> void:
	visual.visible = true
	ground_shadow.visible = true
	aura_light.visible = true


func _can_kill() -> bool:
	return _hide_timer <= 0.0


func _update_audio(delta: float) -> void:
	super._update_audio(delta)
	var vol := -20.0
	if _hunting:
		vol = -3.0
	elif _stalk_timer > 0.0:
		vol = -11.0
	if _hide_timer > 0.0:
		vol = -60.0
	breath_player.volume_db = move_toward(breath_player.volume_db, vol, 20.0 * delta)


func _animate(delta: float) -> void:
	if _hide_timer > 0.0:
		return
	if state == State.CHASE or state == State.LUNGE or state == State.ATTACK:
		super._animate(delta)
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.15
	_play("walk" if moving else "idle")
