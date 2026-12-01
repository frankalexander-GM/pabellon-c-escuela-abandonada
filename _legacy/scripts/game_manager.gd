extends Node

signal fuse_activated(count: int, total: int)
signal all_fuses_active
signal game_over
signal game_won
signal monster_spotted(monster_name: String)

const TOTAL_FUSES := 4

var fuses_active := 0
var game_ended := false
var last_killer := ""
var zone := ""


func register_fuse() -> void:
	if fuses_active >= TOTAL_FUSES:
		return
	fuses_active += 1
	fuse_activated.emit(fuses_active, TOTAL_FUSES)
	if fuses_active == TOTAL_FUSES:
		all_fuses_active.emit()


func trigger_game_over(killer: String = "") -> void:
	if game_ended:
		return
	game_ended = true
	last_killer = killer
	game_over.emit()


func trigger_win() -> void:
	if game_ended:
		return
	game_ended = true
	game_won.emit()


func reset() -> void:
	fuses_active = 0
	game_ended = false
	last_killer = ""
	zone = ""
