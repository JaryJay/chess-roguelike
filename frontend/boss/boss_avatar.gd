class_name BossAvatar extends Node2D

@onready var _player: AnimationPlayer = $AnimationPlayer

func _ready() -> void:
	_player.animation_finished.connect(func(_name: StringName): _player.play(&"idle"))
	_player.play(&"idle")

func react(animation: StringName) -> void:
	_player.stop()
	_player.play(animation)
