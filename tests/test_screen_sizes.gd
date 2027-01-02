extends Node

## Opens every screen at several window sizes to check that nothing is cut off or overlapping, and
## taps and drags pieces using raw window pixels.
##
## User args (after --):
##   --sizes=1280x576,1600x720  window sizes to test instead of the default ones
##   --screenshots=<dir>        save a PNG of each screen to <dir>
##   --quit-after-tests         quit when done

const LONG_SPEECH := "I have ruled this board for a thousand years. Most of them dead."
const BIG_ARMY: Array[Piece.Type] = [
	Piece.Type.QUEEN, Piece.Type.QUEEN, Piece.Type.QUEEN, Piece.Type.ROOK, Piece.Type.ROOK,
	Piece.Type.BISHOP, Piece.Type.BISHOP, Piece.Type.KNIGHT, Piece.Type.KNIGHT, Piece.Type.KNIGHT,
	Piece.Type.BEROLINA, Piece.Type.BEROLINA, Piece.Type.BERSERKER, Piece.Type.BERSERKER,
	Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.PAWN,
]

const TWO_RELICS := RuleSet.Relics.POCKET_WATCH | RuleSet.Relics.THERAPY_COUCH

var _sizes: Array[Vector2i] = [
	Vector2i(1280, 576), Vector2i(1600, 720), Vector2i(1920, 1080), Vector2i(2560, 1600)]
var _screenshot_dir: String = ""
var _size: Vector2i
var _passed := 0
var _failed := 0

func _ready() -> void:
	RunSave.path = "user://test_run.save"
	RunSave.delete()
	Achievements.path = "user://test_achievements.cfg"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			_screenshot_dir = arg.trim_prefix("--screenshots=")
		elif arg.begins_with("--sizes="):
			_sizes.clear()
			for size: String in arg.trim_prefix("--sizes=").split(","):
				_sizes.append(Vector2i(size.get_slice("x", 0).to_int(), size.get_slice("x", 1).to_int()))

	# Games add themselves to the root, which is still busy adding this node
	await get_tree().process_frame
	for size in _sizes:
		_size = size
		get_window().size = size
		await _wait(0.5)
		_check(get_window().size == size, "the window is the requested size", str(get_window().size))
		await _test_title()
		await _test_history()
		await _test_achievements()
		await _test_credits()
		await _test_game_creation()
		await _test_fight()
		await _test_shared_replay()
		await _test_boss_fight()
		await _test_rewards()
		await _test_summary()
	RunSave.delete()

	print("TestScreenSizes: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_title() -> void:
	# The title screen loads these every time, but only expects to be opened once
	Config.loaded = false
	Config.factions.clear()
	Config.difficulties.clear()
	Bosses.loaded = false
	var main: Main = load("res://main.tscn").instantiate()
	add_child(main)
	# Keeps the fights from being recorded
	Settings.asked_to_share_data = true
	main.continue_button.show()
	await _check_screen("title", main)
	main.abandon_modal.show()
	await _check_screen("abandon", main.abandon_modal)
	main.abandon_modal.hide()
	main.classic_modal.show()
	await _check_screen("classic", main.classic_modal)
	main.classic_modal.hide()
	main.settings_menu.open()
	await _check_screen("settings", main.settings_menu)
	main.settings_menu.hide()
	main.free()

func _test_history() -> void:
	DirAccess.remove_absolute(RunHistory.save_path())
	var screen: RunHistoryScreen = load("res://frontend/history/run_history_screen.tscn").instantiate()
	add_child(screen)
	await _check_screen("history_empty", screen)
	screen.free()
	for i in 30:
		var setup := GameSetup.new()
		setup.faction = Config.factions[i % 4]
		setup.difficulty = Config.difficulties[i / 3 % 4]
		setup.piece_types = setup.faction.piece_types + ([Piece.Type.BEROLINA, Piece.Type.JESTER, Piece.Type.BERSERKER] as Array[Piece.Type]).slice(i % 4)
		var fight: int = [1, 3, 15, 5, 5, 7, 10, 2, 15, 4][i * 7 % 10]
		setup.relics = TWO_RELICS if fight > 10 else RuleSet.Relics.POCKET_WATCH if fight > 5 else 0
		var won: bool = fight == 15 and i % 2 == 0
		var stats := RunStats.new()
		stats.fights_won = fight if won else fight - 1
		stats.bosses_defeated = stats.fights_won / GameSetup.BOSS_INTERVAL
		stats.captured = fight * 6
		stats._started_at -= fight * 200_000
		var result := RunHistory.Result.VICTORY if won else RunHistory.Result.CONCEDED if i % 5 == 0 else RunHistory.Result.DEFEAT
		RunHistory.add(result, setup, fight, stats)
	screen = load("res://frontend/history/run_history_screen.tscn").instantiate()
	add_child(screen)
	await _check_screen("history_stats", screen)
	screen._runs_tab.button_pressed = true
	await _wait(0.2)
	await _screenshot("history_runs")
	# The list scrolls, so only what's above it and the first run have to fit
	await _check_screen("history_header", screen.get_node("Root/Margin/V/Header"))
	await _check_screen("history_row", screen._rows.get_child(0).get_node("H"))
	var row: Control = screen._rows.get_child(0)
	var pixel := get_window().get_final_transform() * (row.get_global_transform_with_canvas() * (row.size / 2.0))
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	await _wait(0.6)
	_check(screen.get_child(-1) is RunSummary, "history: tapping a run opens it")
	await _check_screen("history_run", screen.get_child(-1))
	screen.free()
	DirAccess.remove_absolute(RunHistory.save_path())

func _test_achievements() -> void:
	for achievement in AchievementLibrary.achievements.slice(0, 6):
		Achievements._progress[achievement.id] = achievement.goal
	Achievements._progress["captures"] = 145
	var screen: AchievementsScreen = load("res://frontend/achievements/achievements_screen.tscn").instantiate()
	add_child(screen)
	await _wait(0.2)
	await _screenshot("achievements")
	# The list scrolls, so only what's above it has to fit
	await _check_screen("achievements_header", screen.get_node("Root/Margin/V/Header"))
	Achievements.unlocked.emit(AchievementLibrary.find("wins"))
	await _wait(0.5)
	await _check_screen("achievement_toast", AchievementToast)
	await _wait(4.0)
	_check(not AchievementToast.visible, "the achievement goes away again")
	screen.free()
	Achievements._progress.clear()

func _test_credits() -> void:
	var screen: CreditsScreen = load("res://frontend/credits/credits_screen.tscn").instantiate()
	add_child(screen)
	await _wait(0.2)
	await _screenshot("credits")
	# The lists scroll, so only what's above them has to fit
	await _check_screen("credits_header", screen.get_node("Root/Margin/V/Header"))
	for entry in screen._entries:
		screen._open(entry)
		await _check_screen("credits_%s" % entry.name, screen.get_node("Root/Margin/V/Header"))
		if not entry.children.is_empty():
			screen._open(entry.children[0])
			await _check_screen("credits_%s_part" % entry.name, screen.get_node("Root/Margin/V/Header"))
			screen._on_back_button_pressed()
		screen._on_back_button_pressed()
		await _wait(0.1)
	screen.free()

func _test_game_creation() -> void:
	var creation: Node2D = load("res://frontend/ui/game_creation.tscn").instantiate()
	add_child(creation)
	for i in Config.factions.size():
		creation.faction_idx = i
		creation._on_faction_changed()
		creation._set_difficulty(Config.difficulties[i])
		await _wait(0.4)
		await _check_screen("new_game_%d" % i, creation)
		var bottom := _rect_of(creation.flavour_text_label).end.y
		var top := INF
		for sprite: Sprite2D in creation.faction_slider.get_child(i).find_children("*", "Sprite2D", true, false):
			var rect := sprite.get_rect()
			rect.position += (sprite.texture as AtlasTexture).margin.position
			top = minf(top, (sprite.get_global_transform_with_canvas() * rect).position.y)
		_check(top > bottom, "%s stays below its name" % Config.factions[i].display_name, "%s, %s" % [top, bottom])
	creation.free()

func _test_fight() -> void:
	# Keeps the run from writing to the player's own settings file
	Settings.has_inspected_piece = true
	var game := await _open_game(1, Config.factions[0].piece_types)
	await _wait(2.5)
	game.board._inspect_hint.show()
	await _check_screen("fight", game)
	_check_board(game, "fight")
	await _test_pieces(game)
	game.board.promotion_ui.show()
	await _check_screen("promotion", game.board.promotion_ui)
	game.board.promotion_ui.hide()
	game.board.inspect_ui.open(Piece.Type.KING)
	await _wait(1.0)
	await _check_screen("inspect", game.board.inspect_ui)
	game.board.inspect_ui.close()
	await _wait(0.3)
	for relic in RelicLibrary.relics:
		game.relic_popup.open(relic)
		await _check_screen("relic_%s" % relic.id, game.relic_popup)
	game.relic_popup.close()
	game.pause_menu.show()
	await _check_screen("pause", game.pause_menu)
	game.pause_menu.hide()
	game.concede_modal.show()
	await _check_screen("concede", game.concede_modal)
	game.concede_modal.hide()
	game._show_fight_banner()
	await _check_screen("banner", game.fight_banner)
	game.fight_banner.hide()
	game._on_confirm_concede_button_pressed()
	await _wait(1.0)
	game.replay_panel._show_notice("Find it under Replays in the main menu.")
	await _check_replay_panel("review", game.replay_panel)
	_check_board(game, "review")
	game.replay_panel.hide()
	game.data_consent.show()
	await _check_screen("consent", game.data_consent)
	await _close_game(game)

func _test_shared_replay() -> void:
	var setup := GameSetup.new()
	setup.faction = Config.factions[0]
	setup.difficulty = Config.difficulties[0]
	var entry := ReplayLibrary.Entry.new()
	entry.record = GameRecord.create(setup, 15, PiecesGenerator.populate_classic_board(TilesGenerator.generate_classic_board()))
	entry.record.moves.append(entry.record.start.get_available_moves()[0])
	entry.record.conceded = true
	entry.record.result = Match.Result.LOSE
	entry.shared = true
	var viewer: Node = load("res://frontend/replay/replay_viewer.tscn").instantiate()
	add_child(viewer)
	viewer.open(entry, entry.record.replay())
	await _wait(2.0)
	var panel: ReplayPanel = viewer.get_node("ReplayPanel")
	await _check_replay_panel("shared_replay", panel)
	panel._delete_button.pressed.emit()
	await _check_screen("delete", panel._delete_modal)
	panel.get_node("%DeleteModal/Rect/V/KeepButton").pressed.emit()
	_check(not panel._delete_modal.visible, "delete: Back closes the popup")
	viewer.queue_free()
	await _wait(0.1)

func _check_replay_panel(stage: String, panel: ReplayPanel) -> void:
	await _check_screen(stage, panel)
	var frame := _rect_of(panel.get_node("Root/Panel"))
	_check(is_equal_approx(frame.size.x, panel._close_button.size.x), "%s: the panel is as wide as the button below it" % stage, str(frame))
	for control: Control in [panel._notice, panel._close_button]:
		_check(not frame.intersects(_rect_of(control)), "%s: the panel is clear of %s" % [stage, control.name], str(frame))

func _test_boss_fight() -> void:
	var game := await _open_game(15, BIG_ARMY, TWO_RELICS)
	await _wait(4.0)
	game.boss_face_node.clear()
	game.boss_face_node.say(LONG_SPEECH)
	await _wait(3.0)
	game.board._inspect_hint.text = "Pawns and berolinas promote\non gold diamonds. Hold one to learn more."
	game.board._inspect_hint.show()
	await _check_screen("boss", game)
	_check_board(game, "boss")
	# Fold a phone or resize the window halfway through a fight
	get_window().size = Vector2i(1200, 900)
	await _wait(0.5)
	_check_board(game, "resized")
	await _screenshot("resized")
	get_window().size = _size
	await _wait(0.5)
	_check_board(game, "resized back")
	await _close_game(game)

func _test_rewards() -> void:
	var game := await _open_game(2, BIG_ARMY, TWO_RELICS)
	game._clear_board()
	for i in range(0, Rewards.rewards.size(), Game.REWARD_COUNT):
		var offered := Rewards.rewards.slice(i, i + Game.REWARD_COUNT)
		game._offer_rewards(offered)
		await _wait(1.0)
		await _check_screen("rewards_%d" % (i / Game.REWARD_COUNT), game.reward_select_ui)
		for card in game.reward_select_ui._card_nodes:
			var height: float = card.get_node("Face").size.y
			_check(height <= RewardSelectUI.CARDS_HEIGHT, "%s fits on its card" % card.reward.display_name, str(height))
	var relics := RelicLibrary.relics
	for offered: Array in [relics.slice(0, 3), relics.slice(3, 6), relics.slice(4, 7), Rewards.rewards.slice(9, 13)]:
		var cards: Array[Reward] = []
		cards.assign(offered)
		game._offer_rewards(cards)
		await _wait(1.0)
		await _check_screen("rewards_%s" % offered[0].display_name, game.reward_select_ui)
		for card in game.reward_select_ui._card_nodes:
			var height: float = card.get_node("Face").size.y
			_check(height <= RewardSelectUI.CARDS_HEIGHT, "%s fits on its card" % card.reward.display_name, str(height))
	var ui := game.reward_select_ui
	_check(ui._relic_bar._buttons.size() == 2, "rewards: owned relics are shown")
	ui._relic_bar._buttons[RuleSet.Relics.POCKET_WATCH].pressed.emit()
	_check(ui._relic_popup.visible and not ui._relic_popup._take_back_button.visible, "rewards: the watch can be read but not used")
	await _check_screen("rewards_popup", ui._relic_popup)
	var piece: PieceSprite = ui._army_bar.get_pieces()[0]
	var pixel := get_window().get_final_transform() * piece.get_global_transform_with_canvas().origin
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	await _wait(0.1)
	_check(not ui._inspect_ui.visible and not ui._relic_popup.visible, "rewards: tapping behind the popup only closes it")
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	await _wait(0.1)
	_check(ui._inspect_ui.visible, "rewards: pieces can be tapped again afterwards")
	await _close_game(game)

func _test_summary() -> void:
	var game := await _open_game(15, BIG_ARMY)
	game._end_run("defeat", "Defeat", "The Hollow King stopped you on fight 3-5")
	await _wait(0.7)
	await _check_screen("summary", game.run_summary)
	await _close_game(game)

func _open_game(fight: int, army: Array[Piece.Type], relics: int = 0) -> Game:
	var setup := GameSetup.new()
	setup.faction = Config.factions[0]
	setup.difficulty = Config.difficulties[0]
	setup.piece_types = army.duplicate()
	setup.relics = relics
	setup.enemy_credits = setup.difficulty.enemy_credits + (fight - 1) * setup.difficulty.enemy_credit_increment
	var game: Game = load("res://frontend/game.tscn").instantiate()
	add_child(game)
	game.fight_number = fight
	game.init_with_game_setup(setup)
	await _wait(0.1)
	return game

func _close_game(game: Game) -> void:
	game.queue_free()
	await _wait(0.1)

func _test_pieces(game: Game) -> void:
	var board := game.board
	var wrong := 0
	for tile: Vector2i in board.b.tile_map.get_all_tiles():
		for corner: Vector2 in [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]:
			var pixel := _to_pixel(board, tile, corner)
			var viewport_pos := get_window().get_final_transform().affine_inverse() * pixel
			if board.tile_nodes.world_pos_to_board_pos(board._screen_to_world(viewport_pos)) != tile:
				wrong += 1
	_check(wrong == 0, "every tile is found at its own pixels", "%d wrong" % wrong)

	var moves: Array[Move] = []
	board.move_performed.connect(func(mover: Team, move: Move, _after: Board) -> void:
		if mover == Team.PLAYER:
			moves.append(move))
	for drag: bool in [false, true]:
		while board.b.team_to_move != Team.PLAYER:
			await _wait(0.1)
		await _wait(0.6)
		var legal := board.b.get_available_moves().filter(func(m: Move) -> bool: return not m.is_promotion())
		var move: Move = legal.pick_random()
		moves.clear()
		var from := _to_pixel(board, move.from, Vector2(5, -5))
		var to := _to_pixel(board, move.to, Vector2(-5, 5))
		_mouse_button(from, true)
		await _wait(0.05)
		if not drag:
			_mouse_button(from, false)
			await _wait(0.1)
			_mouse_button(to, true)
			await _wait(0.05)
		else:
			_mouse_motion(from.lerp(to, 0.5))
			await _wait(0.05)
			_mouse_motion(to)
			await _wait(0.05)
		_mouse_button(to, false)
		await _wait(0.3)
		var hit := moves.size() == 1 and moves[0].from == move.from and moves[0].to == move.to
		_check(hit, "%s a piece moves it to the right tile" % ("dragging" if drag else "tapping"))

## In real window pixels, which is what the OS reports
func _to_pixel(board: BoardNode, tile: Vector2i, offset: Vector2) -> Vector2:
	var node := board.tile_nodes.get_tile_node(tile)
	return get_window().get_final_transform() * (node.get_global_transform_with_canvas() * offset)

func _mouse_button(pixel: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pixel
	event.global_position = pixel
	Input.parse_input_event(event)

func _mouse_motion(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = pixel
	event.global_position = pixel
	Input.parse_input_event(event)

## The board must be on screen and clear of the UI around it
func _check_board(game: Game, stage: String) -> void:
	var board_rect := Rect2()
	for tile: TileNode in game.board.tile_nodes.get_all_tile_nodes():
		var rect: Rect2 = tile.get_global_transform_with_canvas() * Rect2(-8, -8, 16, 16)
		board_rect = rect if not board_rect.has_area() else board_rect.merge(rect)
	_check(_screen_rect().encloses(board_rect), "%s: the board fits" % stage, str(board_rect))
	var controls := _get_content(game)
	for control in controls:
		_check(not board_rect.intersects(_rect_of(control)), "%s: the board is clear of %s" % [stage, control.name],
			"%s, %s" % [board_rect, _rect_of(control)])

func _check_screen(stage: String, root: Node) -> void:
	await _wait(0.2)
	await _screenshot(stage)
	var controls := _get_content(root)
	_check(not controls.is_empty(), "%s: has something to check" % stage)
	var problems: Array[String] = []
	for i in controls.size():
		var rect := _rect_of(controls[i])
		if not _screen_rect().encloses(rect):
			problems.append("%s is cut off at %s" % [controls[i].name, rect])
		for j in range(i + 1, controls.size()):
			if rect.grow(-1.0).intersects(_rect_of(controls[j])):
				problems.append("%s overlaps %s" % [controls[i].name, controls[j].name])
	_check(problems.is_empty(), "%s: everything fits" % stage, ", ".join(problems))

## Every visible text and button
func _get_content(root: Node) -> Array[Control]:
	var controls: Array[Control] = []
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		if (control is Label and control.text) or control is RichTextLabel or control is BaseButton:
			controls.append(control)
	return controls

func _rect_of(control: Control) -> Rect2:
	var rect := Rect2(Vector2.ZERO, control.size)
	# Labels are often wider than their text
	if control is Label:
		rect = Rect2()
		for i in control.text.length():
			var character: Rect2 = control.get_character_bounds(i)
			if character.has_area():
				rect = character if not rect.has_area() else rect.merge(character)
	elif control is RichTextLabel:
		rect.size.y = control.get_content_height()
	return control.get_global_transform_with_canvas() * rect

func _screen_rect() -> Rect2:
	return get_viewport().get_visible_rect()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL %dx%d %s: %s" % [_size.x, _size.y, label, detail])

func _screenshot(stage: String) -> void:
	if _screenshot_dir.is_empty():
		return
	# Waiting for a frame would hang while the window is covered, since macOS stops drawing it
	RenderingServer.force_draw()
	get_window().get_texture().get_image().save_png(
		_screenshot_dir.path_join("%dx%d_%s.png" % [_size.x, _size.y, stage]))
