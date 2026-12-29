class_name ReplayViewer extends Node2D

## Plays back a game from the replay list

@onready var _board: BoardNode = $BoardNode
@onready var _panel: ReplayPanel = $ReplayPanel

func open(entry: ReplayLibrary.Entry, boards: Array[Board]) -> void:
	Team.player_is_white = entry.record.player_is_white
	_panel.open_from_library(_board, entry, boards)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	get_tree().change_scene_to_file("res://frontend/replay/replays_screen.tscn")
	queue_free()
