extends StaticBody3D

@onready var inside_point: Marker3D = $InsidePoint
@onready var exit_point: Marker3D = $ExitPoint
@onready var audio: AudioStreamPlayer3D = $Audio


func interact(player: Node) -> void:
	if player == null or not player.has_method("enter_hide"):
		return
	if player.is_hidden:
		if player.current_locker == self:
			player.exit_hide()
			audio.play()
	else:
		player.enter_hide(self, inside_point.global_transform, exit_point.global_transform)
		audio.play()
