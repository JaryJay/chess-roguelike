class_name Game extends Node2D

@onready var board: BoardNode = $BoardNode
@onready var pause_menu: Control = $PauseLayer/Modal
@onready var concede_modal: Control = $PauseLayer/ConcedeModal
@onready var concede_button: Button = $PauseLayer/Modal/Rect/H/ConcedeButton
@onready var exit_button: Button = $PauseLayer/Modal/Rect/H/ExitButton
@onready var fight_label: Label = $PauseLayer/Modal/Rect/H/FightLabel
@onready var fight_banner: Control = $UILayer/HUD/FightBanner
@onready var premoving_checkbox: CheckButton = $PauseLayer/Modal/Rect/H/PremovingCheckBox
@onready var sound_checkbox: CheckButton = $PauseLayer/Modal/Rect/H/SoundCheckBox
@onready var reward_select_ui: RewardSelectUI = $RewardSelectUI
@onready var run_summary: RunSummary = $RunSummary
@onready var data_consent: DataConsent = $DataConsent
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
var _banner_tween: Tween
## True between the end of a fight and whatever follows it, when conceding must not change the result
var _result_pending: bool = false
const GEAR_WHITE := preload("res://assets/ui/gear_white.png")
const GEAR_BLACK := preload("res://assets/ui/gear_black.png")
const BOSS_INTERVAL := GameSetup.BOSS_INTERVAL
const NUM_BOSSES := 3
const REWARD_COUNT := 3
const CLOVER_REWARD_COUNT := 4
const RELIC_COUNT := 3
const WIN_DELAY := 1.0
const LOSS_DELAY := 1.2
# Long enough to read the boss's last line
const BOSS_DELAY := 2.8
const BANNER_TIME := 1.8

func _ready() -> void:
	pause_menu.visibility_changed.connect(_update_hud)
	concede_modal.visibility_changed.connect(_update_hud)

# The menus don't cover the whole screen, so the HUD would stick out from behind them
func _update_hud() -> void:
	hud.visible = not (pause_menu.visible or concede_modal.visible)

func init_with_game_setup(_game_setup: GameSetup) -> void:
	self.game_setup = _game_setup
	_init_settings_ui()
	# Starting over replaces the saved run
	var abandoned := RunSave.read()
	if abandoned:
		RunHistory.add_abandoned(abandoned)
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
	sound_checkbox.button_pressed = Settings.sound_enabled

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
	turn_indicator.make_room_for_relics(game_setup.relics != 0)
	_update_pocket_watch()
	_setup_boss_controller_if_needed()
	_show_first_turn()
	_show_fight_banner()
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

func _show_fight_banner() -> void:
	if _banner_tween:
		_banner_tween.kill()
	fight_banner.hide()
	if board.b.is_match_over():
		return
	%BannerFightLabel.visible = not game_setup.classic_mode
	%BannerFightLabel.text = _fight_text()
	%SideLabel.text = "You play as %s" % ("white" if Team.player_is_white else "black")
	%SideIcon.material = PieceSprite2D.material_for(Team.player_is_white)
	fight_banner.show()
	fight_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(fight_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(BANNER_TIME)
	_banner_tween.tween_property(fight_banner, "modulate:a", 0.0, 0.4)
	_banner_tween.tween_callback(fight_banner.hide)

func _fight_text(prefix: String = "Fight") -> String:
	var text := "%s %s" % [prefix, GameSetup.fight_name(fight_number)]
	return text + " Boss" if fight_number % BOSS_INTERVAL == 0 else text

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
		if concede_modal.visible:
			_on_keep_playing_button_pressed()
		elif pause_menu.visible:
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
	Achievements.record_fight(game_setup, stats, _record, board.b)
	match game_result:
		Match.Result.WIN:
			stats.fights_won += 1
			# Boss fights move on once the checkmate animation is over
			if not game_setup.is_boss_fight:
				_after(WIN_DELAY, _review_fight.bind(_advance_after_win))
		Match.Result.LOSE:
			var subtitle := "Checkmated on fight %s" % GameSetup.fight_name(fight_number)
			if game_setup.is_boss_fight:
				subtitle = "%s stopped you on fight %s" % [Bosses.get_boss(game_setup.boss_index).name, GameSetup.fight_name(fight_number)]
			elif game_setup.classic_mode:
				subtitle = "You were checkmated"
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
	ui_layer.hide()
	await data_consent.ask()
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
	reward_select_ui.open(game_setup, rewards, _fight_text("Next Fight:"))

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
	_finish_run(result)
	_show_summary(title, subtitle)

func _finish_run(result: String) -> void:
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
	RunHistory.add(RunHistory.Result[result.to_upper()], game_setup, fight_number, stats)
	RunSave.delete()

func _show_summary(title: String, subtitle: String) -> void:
	_clear_board()
	ui_layer.hide()
	reward_select_ui.hide()
	await data_consent.ask()
	run_summary.open(stats, game_setup, title, subtitle)

## Lets the player look back at the fight, then save or share it, before moving on
func _review_fight(next: Callable) -> void:
	_after_review = next
	ui_layer.hide()
	_hide_pause_menus()
	relic_popup.close()
	boss_face_node.hide()
	replay_panel.open_after_fight(board, _record)

func _on_replay_panel_closed() -> void:
	replay_panel.hide()
	_after_review.call()

func _advance_after_draw() -> void:
	_result_pending = false
	_clear_board()
	ui_layer.hide()
	await data_consent.ask()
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
	_hide_pause_menus()
	boss_face_node.hide()
	turn_indicator.hide()

func _cancel_board_pointer() -> void:
	if is_instance_valid(board):
		board.cancel_pointer()

func _hide_pause_menus() -> void:
	pause_menu.hide()
	concede_modal.hide()

func _on_concede_button_pressed() -> void:
	%ConcedeDescription.text = "This will end your game." if game_setup.classic_mode else "This will end your run."
	concede_modal.show()
	pause_menu.hide()

func _on_keep_playing_button_pressed() -> void:
	_open_pause_menu()
	concede_modal.hide()

func _on_confirm_concede_button_pressed() -> void:
	_hide_pause_menus()
	if _result_pending or _run_over:
		return
	# Before the review, so that leaving during it can't undo conceding
	_finish_run("conceded")
	var show_summary := _show_summary.bind("Run over", "Conceded on fight %s" % GameSetup.fight_name(fight_number))
	if game_setup.classic_mode:
		show_summary = _show_summary.bind("Game over", "You conceded")
	if reward_select_ui.visible or _record.moves.is_empty():
		show_summary.call()
		return
	_result_pending = true
	_record.result = Match.Result.LOSE
	_record.conceded = true
	Achievements.record_fight(game_setup, stats, _record, board.b)
	_review_fight(show_summary)

func _on_reward_select_ui_finished() -> void:
	# The run was conceded while a reward was still animating
	if _run_over:
		return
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
	_leave("res://main.tscn" if game_setup.classic_mode else "res://frontend/ui/game_creation.tscn")

# The run is already saved after every move
func _on_exit_button_pressed() -> void:
	_leave("res://main.tscn")

func _leave(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
	queue_free()

func _open_pause_menu() -> void:
	fight_label.visible = not game_setup.classic_mode
	fight_label.text = _fight_text("Next Fight:" if reward_select_ui.visible else "Fight")
	concede_button.visible = not (_result_pending or _run_over)
	exit_button.text = "Exit" if _run_over else "Save & Exit"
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

func _on_sound_checkbox_toggled(enabled: bool) -> void:
	Settings.save_sound_enabled(enabled)
