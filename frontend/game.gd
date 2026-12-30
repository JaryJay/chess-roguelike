class_name Game extends Node2D

@onready var board: BoardNode = $BoardNode
@onready var pause_menu: Control = $PauseLayer/Modal
@onready var premoving_checkbox: CheckButton = $PauseLayer/Modal/Rect/H/PremovingCheckBox
@onready var reward_select_ui: RewardSelectUI = $RewardSelectUI
@onready var run_summary: RunSummary = $RunSummary
@onready var replay_panel: ReplayPanel = $ReplayPanel
@onready var ui_layer: CanvasLayer = $UILayer
@onready var hud: Control = $UILayer/HUD
@onready var pause_button: TextureButton = $UILayer/HUD/PauseButton
@onready var relic_bar: RelicBar = $UILayer/HUD/RelicBar
@onready var relic_popup: RelicPopup = $RelicPopup
@onready var turn_indicator: TurnIndicator = $UILayer/HUD/TurnIndicator
@onready var boss_face_node: BossFaceNode = $BossFaceNode
@onready var boss_fight_controller: BossFightController = $BossFightController

var game_setup: GameSetup
var saved_game_result: Match.Result

var fight_number: int = 1
var stats := RunStats.new()
var _run_over: bool = false
var _offered_rewards: Array[Reward] = []
## What to offer once the player has a relic
var _next_rewards: Array[Reward] = []
var _used_pocket_watch := false
var _record: GameRecord
var _after_review: Callable
## True between the end of a fight and whatever follows it, when conceding must not change the result
var _result_pending: bool = false
const GEAR_WHITE := preload("res://assets/ui/gear_white.png")
const GEAR_BLACK := preload("res://assets/ui/gear_black.png")
const BOSS_INTERVAL := 5
const NUM_BOSSES := 3
const REWARD_COUNT := 3
const CLOVER_REWARD_COUNT := 4
const RELIC_COUNT := 3
const WIN_DELAY := 1.0
const LOSS_DELAY := 1.2
# Long enough to read the boss's last line
const BOSS_DELAY := 2.8

func _ready() -> void:
	pause_menu.visibility_changed.connect(_update_hud)

# The menu doesn't cover the whole screen, so the HUD would stick out from behind it
func _update_hud() -> void:
	hud.visible = not pause_menu.visible

func init_with_game_setup(_game_setup: GameSetup) -> void:
	self.game_setup = _game_setup
	_init_settings_ui()
	_track("run_started")
	_start_fight()

func init_with_save(save: RunSave) -> void:
	game_setup = save.game_setup
	fight_number = save.fight_number
	stats = save.stats
	Team.player_is_white = save.player_is_white
	_used_pocket_watch = save.used_pocket_watch
	_init_settings_ui()
	if save.rewards.is_empty():
		_start_fight(save.board, save.record)
	else:
		_clear_board()
		_offer_rewards(save.rewards)

func _init_settings_ui() -> void:
	premoving_checkbox.button_pressed = Settings.premoving_enabled
	# Phone apps aren't expected to quit themselves
	$PauseLayer/Modal/Rect/H/QuitButton.visible = not OS.has_feature("mobile")

# Note: initial board's game_over signal is connected via the scene file
func _start_fight(saved_board: Board = null, saved_record: GameRecord = null) -> void:
	_apply_boss_setup_if_needed()
	if not saved_board:
		_pick_side()
		stats.start_fight()
		_used_pocket_watch = false
	pause_button.texture_normal = GEAR_WHITE if Team.player_is_white else GEAR_BLACK
	_bind_board()
	board.init_with_game_setup(game_setup, saved_board)
	_record = saved_record if saved_record else GameRecord.create(game_setup, fight_number, board.b)
	_result_pending = board.b.is_match_over()
	relic_bar.set_relics(game_setup.relics)
	_update_pocket_watch()
	_setup_boss_controller_if_needed()
	_show_first_turn()
	_save_run(board.b)

func _save_run(current_board: Board, rewards: Array[Reward] = []) -> void:
	if _run_over:
		return
	var save := RunSave.new()
	save.game_setup = game_setup
	save.fight_number = fight_number
	save.stats = stats
	save.used_pocket_watch = _used_pocket_watch
	save.player_is_white = Team.player_is_white
	save.board = current_board
	save.record = _record if current_board else null
	save.rewards = rewards
	save.write()

# Has to come before saving the run, which includes how many events it has sent
func _track(event_name: String, data: Dictionary = {}) -> void:
	if _run_over:
		return
	data.merge({
		"mode": "classic" if game_setup.classic_mode else "roguelike",
		"faction": game_setup.faction.name if game_setup.faction else "",
		"difficulty": game_setup.difficulty.name,
		"fight": fight_number,
		"army": game_setup.piece_types.map(func(t: Piece.Type): return Piece.TYPE_TO_STRING[t]),
	})
	Telemetry.track(event_name, stats, data)

func init_randomly() -> void:
	board.init_randomly()

func _apply_boss_setup_if_needed() -> void:
	if not game_setup.classic_mode and fight_number % BOSS_INTERVAL == 0 and fight_number <= BOSS_INTERVAL * NUM_BOSSES:
		game_setup.is_boss_fight = true
		game_setup.boss_index = (fight_number / BOSS_INTERVAL) - 1
	else:
		game_setup.is_boss_fight = false
		game_setup.boss_index = -1

func _pick_side() -> void:
	if game_setup.is_boss_fight:
		Team.player_is_white = not Bosses.get_boss(game_setup.boss_index).is_white
	else:
		Team.player_is_white = not game_setup.difficulty.random_side or randf() < 0.5

func _setup_boss_controller_if_needed() -> void:
	if game_setup.is_boss_fight:
		var boss_data := Bosses.get_boss(game_setup.boss_index)
		boss_fight_controller.setup(boss_data, board, board.ai_thread2, boss_face_node)
		board.boss_checkmate_complete.connect(_on_boss_defeated)
	else:
		boss_face_node.hide()

func _show_first_turn() -> void:
	# Nobody can move during a boss's intro
	if game_setup.is_boss_fight:
		board.boss_intro_finished.connect(func(): turn_indicator.show_turn(board.b))
	else:
		turn_indicator.show_turn(board.b)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		if pause_menu.visible:
			_close_pause_menu()
		else:
			_open_pause_menu()
		get_viewport().set_input_as_handled()

func _on_board_node_game_over(game_result: Match.Result) -> void:
	saved_game_result = game_result
	_record.result = game_result
	_result_pending = true
	relic_popup.close()
	if game_result == Match.Result.WIN and not board.b.is_team_in_check(Team.ENEMY_AI):
		relic_bar.pulse(RuleSet.Relics.LAUREL_WREATH)
	_track("fight_ended", {
		"result": Match.Result.find_key(game_result).to_lower(),
		"boss": Bosses.get_boss(game_setup.boss_index).name if game_setup.is_boss_fight else "",
		"player_is_white": Team.player_is_white,
		"enemy_credits": game_setup.enemy_credits,
		"moves": stats.fight_moves(),
		"seconds": stats.fight_seconds(),
	})
	match game_result:
		Match.Result.WIN:
			stats.fights_won += 1
			# Boss fights move on once the checkmate animation is over
			if not game_setup.is_boss_fight:
				_after(WIN_DELAY, _review_fight.bind(_advance_after_win))
		Match.Result.LOSE:
			var subtitle := "Checkmated on fight %d" % fight_number
			if game_setup.is_boss_fight:
				subtitle = "%s stopped you on fight %d" % [Bosses.get_boss(game_setup.boss_index).name, fight_number]
			_after(BOSS_DELAY if game_setup.is_boss_fight else LOSS_DELAY,
				_review_fight.bind(_end_run.bind("defeat", "Defeat", subtitle)))
		_:
			_after(BOSS_DELAY if game_setup.is_boss_fight else WIN_DELAY, _review_fight.bind(_advance_after_draw))

func _on_boss_defeated() -> void:
	stats.bosses_defeated += 1
	if game_setup.boss_index == NUM_BOSSES - 1:
		_after(BOSS_DELAY, _review_fight.bind(_end_run.bind("victory", "Victory!", "All three bosses have fallen.")))
	else:
		_after(BOSS_DELAY, _review_fight.bind(_advance_after_win))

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
		var relics: Array[Reward] = []
		if game_setup.is_boss_fight:
			relics = RelicLibrary.pick(game_setup, RELIC_COUNT)
		_offer_rewards(relics if not relics.is_empty() else _pick_upgrades())

func _pick_upgrades() -> Array[Reward]:
	var has_clover := game_setup.relics & RuleSet.Relics.FOUR_LEAF_CLOVER
	return Rewards.pick(game_setup, CLOVER_REWARD_COUNT if has_clover else REWARD_COUNT)

func _offer_rewards(rewards: Array[Reward]) -> void:
	_offered_rewards = rewards
	_save_run(null, rewards)
	ui_layer.hide()
	reward_select_ui.open(game_setup, rewards)

func _on_reward_select_ui_reward_applied(reward: Reward, outcome: int) -> void:
	_track("reward_chosen", {
		"offered": _offered_rewards.map(func(r: Reward): return r.display_name),
		"chosen": reward.display_name,
		"outcome": outcome,
	})
	if reward.get_kind() == Reward.Kind.RELIC:
		_next_rewards = _pick_upgrades()
	_save_run(null, _next_rewards)

func _end_run(result: String, title: String, subtitle: String) -> void:
	if _run_over:
		return
	_track("run_ended", {
		"result": result,
		"fights_won": stats.fights_won,
		"bosses_defeated": stats.bosses_defeated,
		"moves": stats.moves,
		"captured": stats.captured,
		"lost": stats.lost,
		"promotions": stats.promotions,
		"seconds": stats.seconds(),
	})
	_run_over = true
	RunSave.delete()
	_clear_board()
	ui_layer.hide()
	reward_select_ui.hide()
	run_summary.open(stats, game_setup, title, subtitle)

## Lets the player look back at the fight, then save or share it, before moving on
func _review_fight(next: Callable) -> void:
	_after_review = next
	ui_layer.hide()
	pause_menu.hide()
	relic_popup.close()
	boss_face_node.hide()
	replay_panel.open_after_fight(board, _record)

func _on_replay_panel_closed() -> void:
	replay_panel.hide()
	_after_review.call()

func _advance_after_draw() -> void:
	_result_pending = false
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
	pause_menu.hide()
	boss_face_node.hide()
	turn_indicator.hide()

func _cancel_board_pointer() -> void:
	if is_instance_valid(board):
		board.cancel_pointer()

func _on_concede_button_pressed() -> void:
	pause_menu.hide()
	if _result_pending:
		return
	var end_run := _end_run.bind("conceded", "Run over", "Conceded on fight %d" % fight_number)
	if _record.moves.is_empty():
		end_run.call()
		return
	_result_pending = true
	_record.result = Match.Result.LOSE
	_record.conceded = true
	# Otherwise closing the app during the review would undo conceding
	RunSave.delete()
	_review_fight(end_run)

func _on_reward_select_ui_finished() -> void:
	if not _next_rewards.is_empty():
		var rewards := _next_rewards
		_next_rewards = []
		_offer_rewards(rewards)
		return
	recreate_board()

func recreate_board() -> void:
	# A reward still animating when the run was conceded ends up here
	if _run_over:
		return
	ui_layer.show()
	board = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(board)
	board.game_over.connect(_on_board_node_game_over)
	_start_fight()

func _bind_board() -> void:
	board.move_performed.connect(
		func(mover: Team, move: Move, after_board: Board):
			stats.record_move(mover, move)
			_record.moves.append(move)
			turn_indicator.show_turn(after_board)
			_save_run(after_board)
			_update_pocket_watch())

func _can_take_back() -> bool:
	return game_setup.relics & RuleSet.Relics.POCKET_WATCH != 0 and not _used_pocket_watch and not _result_pending \
		and board.b.team_to_move == Team.PLAYER and _record.moves.size() >= 2

func _update_pocket_watch() -> void:
	relic_bar.set_used(RuleSet.Relics.POCKET_WATCH, _used_pocket_watch)
	relic_popup.set_pocket_watch(_can_take_back(), _used_pocket_watch)

func _on_relic_popup_take_back_pressed() -> void:
	if not _can_take_back():
		return
	var after := board.b
	var undone := _record.moves.slice(-2)
	var before := _record.rewind(undone.size())
	if before == null:
		return
	_used_pocket_watch = true
	stats.undo_moves(before, after, undone)
	boss_fight_controller.forget_evaluation()
	board.take_back(before, _record.moves.back() if not _record.moves.is_empty() else null)
	turn_indicator.show_turn(before)
	_save_run(before)
	_update_pocket_watch()

func _on_relic_bar_relic_pressed(relic: Relic) -> void:
	_cancel_board_pointer()
	relic_popup.open(relic)

func _on_run_summary_closed() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")
	queue_free()

func _on_quit_button_pressed() -> void:
	get_tree().quit()

func _open_pause_menu() -> void:
	pause_menu.show()
	_cancel_board_pointer()
	pause_menu.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pause_menu, "modulate:a", 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)

func _close_pause_menu() -> void:
	var tw := create_tween()
	tw.tween_property(pause_menu, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
	tw.tween_callback(pause_menu.hide)

func _on_pause_button_pressed() -> void:
	_open_pause_menu()

func _on_resume_button_pressed() -> void:
	_close_pause_menu()

func _on_premoving_checkbox_toggled(enabled: bool) -> void:
	Settings.save_premoving_enabled(enabled)
	if not enabled:
		board.clear_premoves()
