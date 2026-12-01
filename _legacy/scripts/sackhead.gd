extends Monster

@export_group("El Saco")
@export var hear_running_range: float = 20.0
@export var hear_walking_range: float = 7.0
@export var sprint_speed: float = 4.8
@export var track_time: float = 5.0

var _track := 0.0
var _announced := false


func _hears_player_school() -> bool:
	if player == null or player.hidden:
		return false
	var d := global_position.distance_to(player.global_position)
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.4
	if not moving:
		return false
	var limit := hear_running_range if player.is_running else hear_walking_range
	return d <= limit


func _custom_think(delta: float, sees: bool) -> bool:
	if player == null:
		return false
	var heard := _hears_player_school()
	if sees or heard:
		_last_known = player.global_position
		_track = track_time
	if _track <= 0.0:
		_announced = false
		return false
	if not _announced:
		_announced = true
		spotted.emit(monster_name)
	_track -= delta
	state = State.CHASE
	agent.target_position = _last_known
	_move_toward_target(sprint_speed if heard and not sees else chase_speed, delta)
	if _lunge_cd <= 0.0 and not player.hidden:
		var flat := player.global_position - global_position
		flat.y = 0.0
		if flat.length() <= lunge_range and sees:
			_enter_lunge()
	return true
