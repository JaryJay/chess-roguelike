class_name Game extends Node2D

@onready var board: BoardNode = $BoardNode
@onready var game_over_label: Label = $GameOverLayer/Rect/H/Label
@onready var game_over_rect: Control = $GameOverLayer/Rect
@onready var settings_rect: Control = $SettingsLayer/Rect
@onready var premoving_checkbox: CheckButton = $SettingsLayer/Rect/H/PremovingCheckBox
@onready var reward_select_ui: RewardSelectUI = $RewardSelectUI
@onready var run_complete_rect: Control = $RunCompleteLayer/RunCompleteRect
@onready var boss_face_node: BossFaceNode = $BossFaceNode
@onready var boss_fight_controller: BossFightController = $BossFightController

var game_setup: GameSetup
var saved_game_result: Match.Result

var wins_this_run: int = 0
var fight_number: int = 1
const BOSS_INTERVAL := 5
const NUM_BOSSES := 3

func init_with_game_setup(_game_setup: GameSetup) -> void:
	self.game_setup = _game_setup
	premoving_checkbox.button_pressed = Settings.premoving_enabled
	_apply_boss_setup_if_needed()
	# Note: initial board's game_over signal is connected via the scene file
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
		if game_setup.boss_index == NUM_BOSSES - 1:
			board.boss_checkmate_complete.connect(_on_final_boss_defeated)
		else:
			board.boss_checkmate_complete.connect(_show_game_over_ui)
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
	if game_result == Match.Result.WIN:
		wins_this_run += 1
		if wins_this_run == 1:
			game_over_label.text = "You win!\n1 win this run"
		else:
			game_over_label.text = "You win!\n%s wins this run" % wins_this_run
		# Delay all boss fight UI until after the checkmate animation completes
		if game_setup.is_boss_fight:
			return
	elif game_result == Match.Result.LOSE:
		game_over_label.text = "You lose!"
	elif game_result == Match.Result.DRAW_STALEMATE:
		game_over_label.text = "Stalemate!"
	elif game_result == Match.Result.DRAW_INSUFFICIENT_MATERIAL:
		game_over_label.text = "Draw! Insufficient material"
	elif game_result == Match.Result.DRAW_THREEFOLD_REPETITION:
		game_over_label.text = "Draw! Threefold repetition"

	_show_game_over_ui()

func _on_final_boss_defeated() -> void:
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func():
		run_complete_rect.show()
		run_complete_rect.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(run_complete_rect, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
	)

func _show_game_over_ui() -> void:
	game_over_rect.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(game_over_rect.show)
	tw.tween_interval(0.4)
	tw.tween_property(game_over_rect, "modulate:a", 1.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)

func _on_continue_button_pressed() -> void:
	board.queue_free()
	for piece_node: PieceNode in get_tree().get_nodes_in_group("piece_nodes"):
		piece_node.remove_from_group("piece_nodes")
	for tile_node: TileNode in get_tree().get_nodes_in_group("tile_nodes"):
		tile_node.remove_from_group("tile_nodes")
	game_over_rect.hide()
	settings_rect.hide()
	boss_face_node.hide()

	match saved_game_result:
		Match.Result.WIN:
			fight_number += 1
			game_setup.enemy_credits += game_setup.difficulty.enemy_credit_increment
			if game_setup.classic_mode:
				recreate_board()
			else:
				reward_select_ui.open(game_setup)
		Match.Result.LOSE:
			get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")
			queue_free()
		_: # Draw
			# A drawn boss fight is replayed, so no boss can be skipped
			if not game_setup.is_boss_fight:
				fight_number += 1
				game_setup.enemy_credits += game_setup.difficulty.enemy_credit_increment
			recreate_board()

func _on_concede_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")
	queue_free()

func _on_reward_select_ui_finished() -> void:
	recreate_board()

func recreate_board() -> void:
	_apply_boss_setup_if_needed()
	board = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(board)
	board.game_over.connect(_on_board_node_game_over)
	board.init_with_game_setup(game_setup)
	_setup_boss_controller_if_needed()

func _on_run_complete_return_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")
	queue_free()

func _on_quit_button_pressed() -> void:
	get_tree().quit()

func _open_settings() -> void:
	settings_rect.show()
	settings_rect.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(settings_rect, "modulate:a", 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)

func _close_settings() -> void:
	var tw := create_tween()
	tw.tween_property(settings_rect, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
	tw.tween_callback(settings_rect.hide)

func _on_settings_button_pressed() -> void:
	_open_settings()

func _on_back_button_pressed() -> void:
	_close_settings()

func _on_premoving_checkbox_toggled(enabled: bool) -> void:
	Settings.save_premoving_enabled(enabled)
	if not enabled:
		board.clear_premoves()
