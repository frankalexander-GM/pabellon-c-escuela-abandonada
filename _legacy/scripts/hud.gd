extends CanvasLayer

@onready var battery_bar: ProgressBar = $BatteryBar
@onready var fuses_label: Label = $FusesLabel
@onready var recharge_label: Label = $RechargeLabel
@onready var zone_label: Label = $ZoneLabel
@onready var prompt_label: Label = $PromptLabel
@onready var vignette: TextureRect = $Vignette
@onready var whisper_label: Label = $WhisperLabel
@onready var spotted_label: Label = $SpottedLabel
@onready var overlay: Control = $Overlay
@onready var title_label: Label = $Overlay/Title
@onready var hint_label: Label = $Overlay/Hint
@onready var blood_screen: TextureRect = $BloodScreen
@onready var static_rect: ColorRect = $StaticRect
@onready var retry_button: Button = $Overlay/RetryButton
@onready var menu_button: Button = $Overlay/MenuButton

const WHISPERS := [
	"no mires atrás",
	"él huele tu miedo",
	"la sala te recuerda",
	"no apagues la luz",
	"escucho tus pasos",
	"ya no estás solo",
	"algo te sigue",
	"no corras",
	"las estatuas cambiaron de lugar",
	"no las mires a los ojos",
	"la piedra respira",
	"sonó el timbre... no hay nadie",
	"el conserje sigue barriendo",
	"no entres al aula 4-B",
	"las sillas se movieron solas",
]

var _player: Player = null
var _spotted_timer := 0.0
var _whisper_timer := 18.0
var _whisper_show := 0.0
var _death_stage := 0
var _death_timer := 0.0
var _pending_killer := ""


func _ready() -> void:
	GameManager.fuse_activated.connect(_on_fuse_activated)
	GameManager.game_over.connect(_on_game_over)
	GameManager.game_won.connect(_on_game_won)
	GameManager.monster_spotted.connect(_on_monster_spotted)
	retry_button.pressed.connect(_on_retry_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	overlay.visible = false
	prompt_label.text = ""
	spotted_label.text = ""
	whisper_label.text = ""
	vignette.modulate.a = 0.0
	_update_fuses(GameManager.fuses_active, GameManager.TOTAL_FUSES)
	_update_battery()


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	if _death_stage > 0:
		_tick_death(delta)
		return
	_update_battery()
	_update_zone()
	_update_vignette(delta)
	if overlay.visible:
		return
	_update_prompt()
	_update_spotted(delta)
	_update_whispers(delta)


func _unhandled_input(event: InputEvent) -> void:
	if overlay.visible and event.is_action_pressed("restart"):
		get_tree().paused = false
		get_tree().reload_current_scene()


func _update_battery() -> void:
	if _player == null:
		return
	battery_bar.value = _player.battery_ratio * 100.0
	if _player.is_recharging:
		recharge_label.text = "RECARGANDO LINTERNA %d%%" % int(_player.battery_ratio * 100.0)
	elif _player.battery_ratio <= 0.0:
		recharge_label.text = "SIN ENERGÍA — mantén R para recargar"
	else:
		recharge_label.text = ""


func _update_zone() -> void:
	zone_label.text = GameManager.zone


func _update_vignette(delta: float) -> void:
	var danger := 0.0
	if _player and not _player.hidden:
		for node in get_tree().get_nodes_in_group("monster"):
			var monster := node as Monster
			if monster.state == Monster.State.CHASE or monster.state == Monster.State.LUNGE \
					or monster.state == Monster.State.ATTACK:
				var d := _player.global_position.distance_to(monster.global_position)
				danger = maxf(danger, clampf(1.0 - d / 14.0, 0.0, 1.0))
	vignette.modulate.a = lerpf(vignette.modulate.a, danger * 0.8, 3.0 * delta)


func _update_spotted(delta: float) -> void:
	if _spotted_timer > 0.0:
		_spotted_timer -= delta
		if _spotted_timer <= 0.0:
			spotted_label.text = ""


func _update_whispers(delta: float) -> void:
	_whisper_timer -= delta
	if _whisper_timer <= 0.0:
		whisper_label.text = WHISPERS[randi() % WHISPERS.size()]
		_whisper_show = 5.0
		_whisper_timer = randf_range(22.0, 40.0)
	if _whisper_show > 0.0:
		_whisper_show -= delta
		whisper_label.modulate.a = clampf(_whisper_show, 0.0, 1.0)
	else:
		whisper_label.modulate.a = 0.0


func _update_prompt() -> void:
	if _player == null or overlay.visible:
		return
	if _player.hidden:
		prompt_label.text = "[E] Salir del casillero"
	elif _player.current_interactable and _player.current_interactable.can_interact():
		prompt_label.text = "[E] " + _player.current_interactable.prompt_text
	else:
		prompt_label.text = ""


func _on_monster_spotted(monster_name: String) -> void:
	spotted_label.text = "¡%s TE VIO!" % monster_name.to_upper()
	_spotted_timer = 3.0


func _on_fuse_activated(count: int, total: int) -> void:
	_update_fuses(count, total)


func _update_fuses(count: int, total: int) -> void:
	fuses_label.text = "Fusibles: %d / %d" % [count, total]


func _on_game_over() -> void:
	if _death_stage > 0:
		return
	_death_stage = 1
	_death_timer = 0.0
	_pending_killer = GameManager.last_killer
	_set_gameplay_ui_visible(false)
	blood_screen.visible = false
	static_rect.visible = false


func _tick_death(delta: float) -> void:
	_death_timer += delta
	if _death_stage == 1:
		if _death_timer >= 1.4:
			_death_stage = 2
			_death_timer = 0.0
			static_rect.visible = true
	elif _death_stage == 2:
		if _death_timer >= 0.5:
			_death_stage = 3
			static_rect.visible = false
			blood_screen.visible = true
			var text := "LA SALA TE ENCONTRÓ"
			if not _pending_killer.is_empty():
				text = "TE ATRAPÓ " + _pending_killer.to_upper()
			_show_end_screen(text, Color(1.0, 0.15, 0.15))


func _set_gameplay_ui_visible(on: bool) -> void:
	battery_bar.visible = on
	fuses_label.visible = on
	recharge_label.visible = on
	zone_label.visible = on
	prompt_label.visible = on
	whisper_label.visible = on
	spotted_label.visible = on
	vignette.visible = on


func _on_retry_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_game_won() -> void:
	blood_screen.visible = false
	_show_end_screen("ESCAPASTE DE LA SALA", Color(0.3, 1.0, 0.4))


func _show_end_screen(text: String, color: Color) -> void:
	title_label.text = text
	title_label.add_theme_color_override("font_color", color)
	hint_label.text = "Pulsa R para reiniciar"
	overlay.visible = true
	prompt_label.text = ""
	spotted_label.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
