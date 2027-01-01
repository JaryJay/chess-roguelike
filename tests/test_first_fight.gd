extends Node

## Checks what new players are told and asked: the inspect hint, and sharing data after a fight.
##
## User args (after --):
##   --screenshots=<dir>  save PNGs of each stage to <dir>
##   --quit-after-tests   quit when done

const SPAWN_TIME := 2.5
const GENERAL_HINT := "Hold any piece to see how it moves"
const TILE_HINT := "Hold any tile to see what it does"

var _game: Game
var _screenshot_dir: String = ""
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	Bosses.load_bosses()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			_screenshot_dir = arg.trim_prefix("--screenshots=")
	var had_settings := FileAccess.file_exists(Settings.SETTINGS_PATH)
	var saved := FileAccess.get_file_as_bytes(Settings.SETTINGS_PATH)
	RunSave.path = "user://test_first_fight.save"
	# Nothing listens here, so nothing is ever sent
	Telemetry.url = "http://127.0.0.1:1/events"
	Telemetry.queue_path = "user://test_first_fight.json"
	Telemetry._queue.clear()

	await _test_hint()
	await _test_asking_after_win()
	await _test_going_back()
	await _test_asking_after_loss()
	await _test_classic_and_draw()

	_game.queue_free()
	Telemetry.set_sharing(false)
	RunSave.delete()
	DirAccess.remove_absolute(Settings.SETTINGS_PATH)
	if had_settings:
		FileAccess.open(Settings.SETTINGS_PATH, FileAccess.WRITE).store_buffer(saved)
	print("TestFirstFight: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_hint() -> void:
	_forget_settings()
	await _open([[Piece.Type.BERSERKER, Team.ENEMY_AI, Vector2i(3, 3)], [Piece.Type.BEROLINA, Team.PLAYER, Vector2i(5, 5)]])
	_check(_hint() == GENERAL_HINT, "a new player is told to hold a piece")
	_check(_pulsing_tiles() == 0, "nothing pulses yet")
	await _hold(Vector2i(0, 7))
	_check(_hint().begins_with("Pawns and berolinas promote\non gold diamonds"), "then about promotion squares")
	_check(_pulsing_tiles() == 16, "the promotion squares pulse along with it")
	await _wait(0.3)
	_screenshot("promotion_hint")
	await _hold(Vector2i(1, 6))
	_check(_pulsing_tiles() == 0, "they stop once a pawn was looked at")
	_check(_hint() == TILE_HINT, "then they're told to hold a tile")
	await _wait(0.3)
	_screenshot("tile_hint")
	await _hold(Vector2i(4, 4))
	_check(_hint().begins_with("New piece: "), "then about a piece that isn't in normal chess")
	_screenshot("new_piece_hint")
	await _hold(Vector2i(3, 3))
	_check(_hint().begins_with("New piece: Berolina"), "then about the next one")
	await _hold(Vector2i(5, 5))
	_check(_hint().is_empty(), "the hint goes away once they've all been looked at")

	Settings.load_user_settings()
	_check(Settings.has_inspected_piece and Settings.has_inspected_tile and Settings.knows_promotion and Settings.inspected_pieces.size() == 2, "it's remembered after a restart")
	await _open([[Piece.Type.BERSERKER, Team.ENEMY_AI, Vector2i(3, 3)]])
	_check(_hint().is_empty(), "no hint for a piece that was looked at in an earlier fight")

	for holds_tile: bool in [false, true]:
		_forget_settings()
		Settings.has_inspected_piece = true
		await _open([[Piece.Type.BEROLINA, Team.ENEMY_AI, Vector2i(3, 3)]], Piece.Type.BEROLINA)
		_check(_hint().begins_with("Berolinas promote\non gold diamonds"), "the hint is about berolinas when there are no pawns")
		await _hold(Vector2i(2, 0) if holds_tile else Vector2i(3, 3))
		_check(Settings.knows_promotion and _pulsing_tiles() == 0, "holding %s teaches it" % ("a diamond" if holds_tile else "a berolina"))
		_check((_hint() == TILE_HINT) == not holds_tile, "only a held tile skips the tile hint")

	_forget_settings()
	Settings.has_inspected_piece = true
	await _open([[Piece.Type.PAWN, Team.PLAYER, Vector2i(4, 1)]])
	_mouse_button(Vector2i(4, 1), true)
	_mouse_button(Vector2i(4, 1), false)
	_mouse_button(Vector2i(4, 0), true)
	_mouse_button(Vector2i(4, 0), false)
	_game.board._on_promotion_ui_promotion_chosen(Piece.Type.QUEEN)
	_check(_hint() == TILE_HINT and Settings.knows_promotion, "promoting a pawn teaches it too")

func _test_asking_after_win() -> void:
	_forget_settings()
	await _open([])
	Telemetry.track("run_started", _game.stats, {})
	_check(not _asking() and Telemetry._queue.size() == 1, "nothing is asked during the fight, and its data waits")
	_game._advance_after_win()
	await _wait(0.3)
	_check(_asking() and not _game.reward_select_ui.visible, "the question comes before the rewards")
	_check(not _game.ui_layer.visible, "the gear is hidden behind the question")
	_screenshot("consent")
	_press_button("DeclineButton")
	await _wait(0.3)
	_check(not _asking() and _game.reward_select_ui.visible, "the rewards follow the answer")
	_check(Telemetry._queue.is_empty() and Settings.asked_to_share_data, "declining deletes the waiting data")
	_check(_game.fight_number == 2, "the run moves on once")

	await _open([])
	_game._advance_after_win()
	await _wait(0.1)
	_check(not _asking() and _game.reward_select_ui.visible, "it isn't asked twice")

func _test_going_back() -> void:
	_forget_settings()
	await _open([])
	Telemetry.track("run_started", _game.stats, {})
	_game._advance_after_win()
	await _wait(0.1)
	BackButton._go_back()
	await _wait(0.1)
	_check(not _asking() and _game.reward_select_ui.visible and not _game.pause_menu.visible, "going back skips the question")
	_check(not Settings.asked_to_share_data and Telemetry._queue.size() == 1, "a skipped question isn't an answer")

func _test_asking_after_loss() -> void:
	_forget_settings()
	await _open([])
	_game._on_confirm_concede_button_pressed()
	await _wait(0.1)
	_check(_asking() and not _game.run_summary.visible, "the question comes before the summary")
	_press_button("ShareButton")
	await _wait(0.1)
	_check(_game.run_summary.visible and Settings.share_data, "the summary follows the answer")
	_check(Telemetry._queue.any(func(e: Dictionary): return e["name"] == "run_ended"), "the first run's data is ready to send")

func _test_classic_and_draw() -> void:
	for classic: bool in [true, false]:
		_forget_settings()
		await _open([])
		_game.game_setup.classic_mode = classic
		if classic:
			_game._advance_after_win()
		else:
			_game._advance_after_draw()
		await _wait(0.1)
		var label := "a classic win" if classic else "a draw"
		_check(_asking(), "%s asks too" % label)
		_press_button("DeclineButton")
		await _wait(0.3)
		_check(is_instance_valid(_game.board) and _game.ui_layer.visible and _game.board.state == BoardNode.BoardNodeState.INITIALIZED, "%s goes on to the next board" % label)

## Like a fresh install
func _forget_settings() -> void:
	DirAccess.remove_absolute(Settings.SETTINGS_PATH)
	Telemetry._queue.clear()
	Settings.load_user_settings()
	Settings.has_inspected_piece = false
	Settings.inspected_pieces = []
	Settings.knows_promotion = false
	Settings.has_inspected_tile = false

func _open(extra_pieces: Array, pawn_type := Piece.Type.PAWN) -> void:
	if _game:
		_game.queue_free()
		await _wait(0.1)
		GameCamera._instance = null
	var b := Board.new()
	var tiles: Array[Vector2i] = []
	for y in 8:
		for x in 8:
			tiles.append(Vector2i(x, y))
	b.tile_map.set_tiles(tiles)
	for entry: Array in [[Piece.Type.KING, Team.ENEMY_AI, Vector2i(7, 0)], [Piece.Type.KING, Team.PLAYER, Vector2i(0, 7)],
			[pawn_type, Team.PLAYER, Vector2i(1, 6)]] + extra_pieces:
		b.piece_map.put_piece(entry[2], Piece.new(entry[0], entry[1], entry[2]))
	b.team_to_move = Team.PLAYER
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[0]
	save.game_setup.faction = Config.factions[0]
	save.game_setup.piece_types = [Piece.Type.PAWN]
	save.game_setup.enemy_credits = 500
	save.fight_number = 1
	save.stats = RunStats.new()
	save.player_is_white = true
	save.board = b
	_game = load("res://frontend/game.tscn").instantiate()
	add_child(_game)
	_game.init_with_save(save)
	await _wait(SPAWN_TIME)

func _asking() -> bool:
	return _game.data_consent.visible

func _hint() -> String:
	return _game.board._inspect_hint.text if _game.board._inspect_hint.visible else ""

func _pulsing_tiles() -> int:
	return _game.board.tile_nodes.get_all_tile_nodes().filter(func(t: TileNode): return t._pulse_tween != null).size()

func _press_button(button_name: String) -> void:
	(_game.data_consent.find_child(button_name) as Button).pressed.emit()

func _hold(pos: Vector2i) -> void:
	_mouse_button(pos, true)
	await _wait(1.0)
	_check(_game.board.inspect_ui.is_open, "holding %v inspects it" % pos)
	_mouse_button(pos, false)
	_game.board.inspect_ui.close()
	await _wait(0.3)

func _mouse_button(pos: Vector2i, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = get_viewport().get_canvas_transform() * _game.board.tile_nodes.get_tile_node(pos).global_position
	get_viewport().push_input(event, true)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)

func _screenshot(stage: String) -> void:
	if _screenshot_dir.is_empty():
		return
	# Waiting for a frame would hang while the window is covered, as macOS stops drawing it
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png(_screenshot_dir.path_join("%s.png" % stage))
