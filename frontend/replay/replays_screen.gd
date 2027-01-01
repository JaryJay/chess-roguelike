class_name ReplaysScreen extends CanvasLayer

const EMPTY_TEXT := "Save a game after a fight to see it here. To watch someone else's, copy their message and tap Paste."
const NOT_FOUND_TEXT := "No replay found. Copy the whole message, then tap Paste again."
const UNPLAYABLE_TEXT := "This game was played on a different version of Checkrift, so it can't be replayed."

const ROW_SCENE := preload("res://frontend/replay/replay_row.tscn")

@onready var _notice: Label = %Notice
@onready var _rows: VBoxContainer = %Rows

func _ready() -> void:
	var entries := ReplayLibrary.list()
	_show_notice(EMPTY_TEXT if entries.is_empty() else "")
	for entry in entries:
		var row: ReplayRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_entry(entry)
		row.pressed.connect(_open.bind(entry))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()

func _show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()

func _open(entry: ReplayLibrary.Entry) -> void:
	var boards := entry.record.replay()
	if boards.is_empty():
		_show_notice(UNPLAYABLE_TEXT)
		return
	var viewer: ReplayViewer = load("res://frontend/replay/replay_viewer.tscn").instantiate()
	get_tree().root.add_child(viewer)
	viewer.open(entry, boards)
	if entry.shared:
		Achievements.earn("view_shared")
	queue_free()

func _on_paste_button_pressed() -> void:
	open_shared(DisplayServer.clipboard_get())

func open_shared(text: String) -> void:
	var record := GameRecord.from_code(text)
	if record == null:
		_show_notice(NOT_FOUND_TEXT)
		return
	if record.replay().is_empty():
		_show_notice(UNPLAYABLE_TEXT)
		return
	ReplayLibrary.save(record, true)
	var entry := ReplayLibrary.find(record)
	if entry == null:
		# Saving failed, but it can still be watched
		entry = ReplayLibrary.Entry.new()
		entry.record = record
		entry.shared = true
	_open(entry)

func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
	queue_free()
