class_name Game extends Node2D

@onready var board: BoardNode = $BoardNode
@onready var game_over_label: Label = $GameOverLayer/Rect/H/Label
@onready var game_over_rect: Control = $GameOverLayer/Rect
@onready var settings_rect: Control = $SettingsLayer/Rect
@onready var premoving_checkbox: CheckButton = $SettingsLayer/Rect/H/PremovingCheckBox
@onready var reward_select_ui: RewardSelectUI = $RewardSelectUI
@onready var run_summary: RunSummary = $RunSummary
@onready var ui_layer: CanvasLayer = $UILayer
@onready var boss_face_node: BossFaceNode = $BossFaceNode
@onready var boss_fight_controller: BossFightController = $BossFightController

var game_setup: GameSetup
var saved_game_result: Match.Result

var fight_number: int = 1
var stats := RunStats.new()
var _run_over: bool = false
## True between a win or loss and whatever follows it, when conceding must not change the result
var _result_pending: bool = false
const BOSS_INTERVAL := 5
const NUM_BOSSES := 3
const WIN_DELAY := 0.6
const LOSS_DELAY := 1.2
# Long enough to read the boss's last line
const BOSS_DELAY := 2.8

func init_with_game_setup(_game_setup: GameSetup) -> void:
	self.game_setup = _game_setup
	premoving_checkbox.button_pressed = Settings.premoving_enabled
	_apply_boss_setup_if_needed()
	# Note: initial board's game_over signal is connected via the scene file
	_bind_board()
	board.init_with_game_setup(game_setup)
	_setup_boss_controller_if_needed()

func init_randomly() -> void:
	board.init_randomly()

func _apply_boss_setup_if_needed() -> void:
	if not game_setup.classic_mode and fight_number % BOSS_INTERVAL == 0 and fight_number <= BOSS_INTERVAL * NUM_BOSSES:
		game_setup.is_boss_fight = true
		game_setup.boss_index = (fight_number / BOSS_INTERVAL) - 1
	else:
		game_setup.is_boss_fight = false
		game_setup.boss_index = -1

func _setup_boss_controller_if_needed() -> void:
	if game_setup.is_boss_fight:
		var boss_data := Bosses.get_boss(game_setup.boss_index)
		boss_fight_controller.setup(boss_data, board, board.ai_thread2, boss_face_node)
		board.boss_checkmate_complete.connect(_on_boss_defeated)
	else:
		boss_face_node.hide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		if settings_rect.visible:
			_close_settings()
		else:
			_open_settings()
		get_viewport().set_input_as_handled()

func _on_board_node_game_over(game_result: Match.Result) -> void:
	saved_game_result = game_result
	match game_result:
		Match.Result.WIN:
			_result_pending = true
			stats.fights_won += 1
			# Boss fights move on once the checkmate animation is over
			if not game_setup.is_boss_fight:
				_after(WIN_DELAY, _advance_after_win)
			return
		Match.Result.LOSE:
			_result_pending = true
			var subtitle := "Checkmated on fight %d" % fight_number
			if game_setup.is_boss_fight:
				subtitle = "%s stopped you on fight %d" % [Bosses.get_boss(game_setup.boss_index).name, fight_number]
			_after(BOSS_DELAY if game_setup.is_boss_fight else LOSS_DELAY, _end_run.bind("Defeat", subtitle))
			return
		Match.Result.DRAW_STALEMATE:
			game_over_label.text = "Stalemate!"
		Match.Result.DRAW_INSUFFICIENT_MATERIAL:
			game_over_label.text = "Draw! Insufficient material"
		Match.Result.DRAW_THREEFOLD_REPETITION:
			game_over_label.text = "Draw! Threefold repetition"

	_show_game_over_ui()

func _on_boss_defeated() -> void:
	stats.bosses_defeated += 1
	if game_setup.boss_index == NUM_BOSSES - 1:
		_after(BOSS_DELAY, _end_run.bind("Victory!", "All three bosses have fallen."))
	else:
		_after(BOSS_DELAY, _advance_after_win)

func _after(delay: float, action: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		if not _run_over:
			action.call()
	)

func _advance_after_win() -> void:
	_result_pending = false
	_clear_board()
	fight_number += 1
	game_setup.enemy_credits += game_setup.difficulty.enemy_credit_increment
	if game_setup.classic_mode:
		recreate_board()
	else:
		reward_select_ui.open(game_setup)

func _end_run(title: String, subtitle: String) -> void:
	if _run_over:
		return
	_run_over = true
	_clear_board()
	ui_layer.hide()
	reward_select_ui.hide()
	run_summary.open(stats, game_setup, title, subtitle)

func _show_game_over_ui() -> void:
	game_over_rect.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(game_over_rect.show)
	tw.tween_callback(_update_board_lock)
	tw.tween_interval(0.4)
	tw.tween_property(game_over_rect, "modulate:a", 1.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)

# Only shown after a draw
func _on_continue_button_pressed() -> void:
	_clear_board()
	# A drawn boss fight is replayed, so no boss can be skipped
	if not game_setup.is_boss_fight:
		fight_number += 1
		game_setup.enemy_credits += game_setup.difficulty.enemy_credit_increment
	recreate_board()

func _clear_board() -> void:
	if is_instance_valid(board):
		board.queue_free()
	for piece_node: PieceNode in get_tree().get_nodes_in_group("piece_nodes"):
		piece_node.remove_from_group("piece_nodes")
	for tile_node: TileNode in get_tree().get_nodes_in_group("tile_nodes"):
		tile_node.remove_from_group("tile_nodes")
	game_over_rect.hide()
	settings_rect.hide()
	boss_face_node.hide()

# The board's touch buttons take taps through any panel drawn over them
func _update_board_lock() -> void:
	if is_instance_valid(board):
		board.input_locked = settings_rect.visible or game_over_rect.visible

func _on_concede_button_pressed() -> void:
	settings_rect.hide()
	if _result_pending:
		_update_board_lock()
		return
	_end_run("Run over", "Conceded on fight %d" % fight_number)

func _on_reward_select_ui_finished() -> void:
	recreate_board()

func recreate_board() -> void:
	# A reward still animating when the run was conceded ends up here
	if _run_over:
		return
	_apply_boss_setup_if_needed()
	board = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(board)
	board.game_over.connect(_on_board_node_game_over)
	_bind_board()
	board.init_with_game_setup(game_setup)
	_setup_boss_controller_if_needed()

func _bind_board() -> void:
	board.move_performed.connect(
		func(mover: Team, move: Move, _after_board: Board): stats.record_move(mover, move))

func _on_run_summary_closed() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")
	queue_free()

func _on_quit_button_pressed() -> void:
	get_tree().quit()

func _open_settings() -> void:
	settings_rect.show()
	_update_board_lock()
	settings_rect.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(settings_rect, "modulate:a", 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)

func _close_settings() -> void:
	var tw := create_tween()
	tw.tween_property(settings_rect, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
	tw.tween_callback(settings_rect.hide)
	tw.tween_callback(_update_board_lock)

func _on_settings_button_pressed() -> void:
	_open_settings()

func _on_back_button_pressed() -> void:
	_close_settings()

func _on_premoving_checkbox_toggled(enabled: bool) -> void:
	Settings.save_premoving_enabled(enabled)
	if not enabled:
		board.clear_premoves()
