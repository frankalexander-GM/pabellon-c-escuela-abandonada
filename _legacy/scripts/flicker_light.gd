extends OmniLight3D

@export var base_energy: float = 0.8
@export var flicker_strength: float = 0.3
@export var flicker_speed: float = 10.0

var _time := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = randf() * TAU


func _process(delta: float) -> void:
	_time += delta * flicker_speed
	var n := sin(_time + _phase) * 0.6 + sin(_time * 2.3 + _phase * 1.7) * 0.4
	light_energy = maxf(0.05, base_energy + n * flicker_strength)
