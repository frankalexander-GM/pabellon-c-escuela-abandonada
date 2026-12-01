extends OmniLight3D

@export var base_energy: float = 1.1
@export var flicker_strength: float = 0.5
@export var flicker_speed: float = 9.0

var _t := 0.0
var _drop := 0.0


func _ready() -> void:
	light_energy = base_energy


func _process(delta: float) -> void:
	if _drop > 0.0:
		_drop -= delta
		light_energy = base_energy * 0.05
		return
	_t += delta * flicker_speed
	var n := sin(_t * 1.7) * sin(_t * 0.63) + 0.5 * sin(_t * 3.1)
	light_energy = maxf(base_energy + n * flicker_strength * 0.18, 0.0)
	if randf() < delta * 0.9:
		_drop = randf_range(0.05, 0.14)
