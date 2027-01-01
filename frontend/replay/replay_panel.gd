class_name ReplayPanel extends CanvasLayer

## Steps a board through a game, next to buttons to save and share it.
## Used both right after a fight and for games from the replay list.

signal closed

const WIDTH := 540.0
const NOTICE_TIME := 3.0

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _details: Label = %Details
@onready var _shared_label: Label = %SharedLabel
@onready var _step_label: Label = %StepLabel
@onready var _first_button: Button = %FirstButton
@onready var _back_button: Button = %BackButton
@onready var _forward_button: Button = %ForwardButton
@onready var _last_button: Button = %LastButton
@onready var _notice: Label = %Notice
@onready var _share_button: Button = %ShareButton
@onready var _save_button: Button = %SaveButton
@onready var _delete_button: Button = %DeleteButton
@onready var _delete_modal: Control = %DeleteModal
@onready var _close_button: Button = %CloseButton

var _board: BoardNode
var _record: GameRecord
var _boards: Array[Board] = []
var _step := 0
var _notice_tween: Tween

## Takes over a board that shows the end of the game
func open_after_fight(board: BoardNode, record: GameRecord) -> void:
	_open(board, record, record.replay())
	_step = _boards.size() - 1
	_board.start_replaying(WIDTH, 0.5)
	_close_button.text = "Continue"
	_save_button.show()
	_delete_button.hide()
	_shared_label.hide()
	_update_save_button()
	# Possible for a fight that was already under way when the game was updated to record them
	_share_button.disabled = _boards.is_empty()
	_save_button.disabled = _save_button.disabled or _boards.is_empty()
	_update_steps()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.4)

## Shows a game from the start, on an empty board. `boards` is the record's replay().
func open_from_library(board: BoardNode, entry: ReplayLibrary.Entry, boards: Array[Board]) -> void:
	_open(board, entry.record, boards)
	_step = 0
	_board.init_with_replay(_boards[0])
	_board.start_replaying(WIDTH)
	_close_button.text = "Back"
	_save_button.hide()
	_delete_button.show()
	_shared_label.visible = entry.shared
	_update_steps()

func _open(board: BoardNode, record: GameRecord, boards: Array[Board]) -> void:
	_board = board
	_record = record
	_boards = boards
	_title.text = record.headline()
	_details.text = record.details()
	_notice.text = ""
	show()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _delete_modal.visible:
		if not event.is_action_pressed("open_settings"):
			return
		_delete_modal.hide()
	elif event.is_action_pressed("ui_left", true):
		_go_to(_step - 1)
	elif event.is_action_pressed("ui_right", true):
		_go_to(_step + 1)
	else:
		return
	get_viewport().set_input_as_handled()

func _go_to(step: int) -> void:
	step = clampi(step, 0, _boards.size() - 1)
	if step == _step or _boards.is_empty():
		return
	_step = step
	_board.show_position(_boards[step], _record.moves[step - 1] if step > 0 else null)
	_update_steps()

func _update_steps() -> void:
	var last := maxi(_boards.size() - 1, 0)
	_step_label.text = "%d / %d" % [maxi(_step, 0), last]
	_first_button.disabled = _step <= 0
	_back_button.disabled = _step <= 0
	_forward_button.disabled = _step >= last
	_last_button.disabled = _step >= last

func _update_save_button() -> void:
	var saved := ReplayLibrary.has(_record)
	_save_button.disabled = saved
	_save_button.text = "Saved" if saved else "Save"

func _show_notice(text: String) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	if _notice_tween:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(NOTICE_TIME)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.3)

func _on_first_button_pressed() -> void:
	_go_to(0)

func _on_back_button_pressed() -> void:
	_go_to(_step - 1)

func _on_forward_button_pressed() -> void:
	_go_to(_step + 1)

func _on_last_button_pressed() -> void:
	_go_to(_boards.size() - 1)

func _on_save_button_pressed() -> void:
	if ReplayLibrary.save(_record, false):
		_show_notice("Find it under Replays in the main menu.")
	else:
		_show_notice("Couldn't save this game.")
	_update_save_button()

func _on_share_button_pressed() -> void:
	var text := _record.share_text()
	if not ShareSheet.is_available():
		DisplayServer.clipboard_set(text)
		_show_notice("Copied! Paste it into any chat.")
		Achievements.earn("share_fight")
		return
	_share_button.disabled = true
	var picture := await SharePicture.create(self, _record, _boards[-1])
	_share_button.disabled = false
	ShareSheet.open(_record.headline(), text, picture)
	# Counted even if the player backs out, since Android can't always tell
	Achievements.earn("share_fight")

func _on_delete_button_pressed() -> void:
	_delete_modal.show()

func _on_keep_button_pressed() -> void:
	_delete_modal.hide()

func _on_confirm_delete_button_pressed() -> void:
	ReplayLibrary.delete(_record)
	closed.emit()

func _on_close_button_pressed() -> void:
	closed.emit()
