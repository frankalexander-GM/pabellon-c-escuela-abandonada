extends Node3D

@onready var exit_door: ExitDoor = $ExitDoor
@onready var ambient: AudioStreamPlayer = $Ambient
@onready var music: AudioStreamPlayer = $Music
@onready var player: Player = $Player

const ZONES := [
	{"name": "Entrada del Colegio", "rect": Rect2(-18, -4, 18, 18)},
	{"name": "Pasillo de los Casilleros", "rect": Rect2(0, -4, 20, 18)},
	{"name": "Aulas Abandonadas", "rect": Rect2(20, -4, 16, 18)},
	{"name": "Sala de Calderas", "rect": Rect2(36, -10, 10, 30)},
]


func _enter_tree() -> void:
	GameManager.reset()


func _ready() -> void:
	for node in get_tree().get_nodes_in_group("monster"):
		var monster := node as Monster
		monster.caught_player.connect(_on_monster_caught)
		monster.spotted.connect(_on_monster_spotted)
	exit_door.escaped.connect(GameManager.trigger_win)
	_setup_ambient()


func _process(delta: float) -> void:
	if player:
		GameManager.zone = _zone_at(player.global_position)
	_update_music(delta)


func _update_music(delta: float) -> void:
	var danger := false
	if player:
		for node in get_tree().get_nodes_in_group("monster"):
			var monster := node as Monster
			if monster.state == Monster.State.CHASE or monster.state == Monster.State.LUNGE:
				if monster.global_position.distance_to(player.global_position) < 22.0:
					danger = true
					break
	var target_db := -4.0 if danger else -14.0
	music.volume_db = move_toward(music.volume_db, target_db, 6.0 * delta)


func _on_monster_caught(monster_name: String) -> void:
	var attacker: Monster = null
	for node in get_tree().get_nodes_in_group("monster"):
		var m := node as Monster
		if m.state != Monster.State.ATTACK:
			continue
		if attacker == null or m.global_position.distance_to(player.global_position) < attacker.global_position.distance_to(player.global_position):
			attacker = m
	if attacker:
		player.begin_death(attacker)
	else:
		player.blood_burst()
	GameManager.trigger_game_over(monster_name)


func _on_monster_spotted(monster_name: String) -> void:
	GameManager.monster_spotted.emit(monster_name)


func _zone_at(pos: Vector3) -> String:
	var flat := Vector2(pos.x, pos.z)
	for zone in ZONES:
		if (zone["rect"] as Rect2).has_point(flat):
			return zone["name"]
	return "Corredores"


func _setup_ambient() -> void:
	_loop_player(ambient)
	_loop_player(music)
	ambient.play()
	music.play()


func _loop_player(p: AudioStreamPlayer) -> void:
	var wav := p.stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
