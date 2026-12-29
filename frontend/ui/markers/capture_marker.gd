class_name CaptureMarker extends Node2D

## Width of the corners at a scale of 1
const SIZE := 240.0

@onready var _animation_player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	visibility_changed.connect(_update_animation)
	_update_animation()

# Restarting on show keeps all the markers on the board in sync
func _update_animation() -> void:
	if is_visible_in_tree():
		_animation_player.play("pulse")
	else:
		_animation_player.stop()
