extends Node3D

@onready var monster: Monster = $Monster
@onready var camera: Camera3D = $Camera3D
@onready var title: Label = $UI/Title
@onready var title_r: Label = $UI/TitleR
@onready var title_c: Label = $UI/TitleC
@onready var controls_panel: Control = $UI/ControlsPanel
@onready var twitch_sound: AudioStreamPlayer = $TwitchSound
@onready var hum: AudioStreamPlayer = $Hum

var _twitch_timer := 0.0
var _twitch_left := 0.0
var _base_yaw := 0.0
var _face_yaw := 0.0
var _glitch_timer := 1.0
var _title_x := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	controls_panel.visible = false
	$UI/PlayButton.pressed.connect(_on_play_pressed)
	$UI/ControlsButton.pressed.connect(_on_controls_pressed)
	$UI/QuitButton.pressed.connect(_on_quit_pressed)
	$UI/ControlsPanel/CloseControlsButton.pressed.connect(_on_close_controls_pressed)
	_loop_stream(hum)
	hum.play()
	if monster:
		monster.set_physics_process(false)
		monster.growl_player.volume_db = -34.0
		_base_yaw = monster.rotation.y
		var to_cam := camera.global_position - monster.global_position
		_face_yaw = atan2(-to_cam.x, -to_cam.z)
	_twitch_timer = randf_range(2.5, 4.5)
	_title_x = title.position.x


func _process(delta: float) -> void:
	if monster:
		_tick_twitch(delta)
	_tick_title(delta)


func _tick_twitch(delta: float) -> void:
	if _twitch_left > 0.0:
		_twitch_left -= delta
		monster.rotation.y = _face_yaw + randf_range(-0.10, 0.10)
		if _twitch_left <= 0.0:
			monster.rotation.y = _base_yaw
			monster.menu_play("idle", 1.0)
		return
	_twitch_timer -= delta
	if _twitch_timer > 0.0:
		return
	_twitch_timer = randf_range(3.0, 6.0)
	_twitch_left = 0.2
	monster.rotation.y = _face_yaw
	monster.menu_play("attack", 2.4)
	twitch_sound.play()


func _tick_title(delta: float) -> void:
	_glitch_timer -= delta
	if _glitch_timer > 0.0:
		return
	_glitch_timer = randf_range(0.8, 2.6)
	var j := randf_range(-2.0, 2.0)
	title.position.x = _title_x + j
	title.modulate.a = randf_range(0.82, 1.0)
	var aberration := randf() < 0.8
	title_r.visible = aberration
	title_c.visible = aberration
	title_r.position.x = _title_x + j + randf_range(1.5, 4.0)
	title_c.position.x = _title_x + j - randf_range(1.5, 4.0)


func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_level.tscn")


func _on_controls_pressed() -> void:
	controls_panel.visible = true


func _on_close_controls_pressed() -> void:
	controls_panel.visible = false


func _on_quit_pressed() -> void:
	get_tree().quit()


func _loop_stream(player_node: AudioStreamPlayer) -> void:
	var wav := player_node.stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
