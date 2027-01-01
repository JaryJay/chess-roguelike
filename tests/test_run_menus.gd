extends Node

## Checks leaving and conceding a run, fight numbers, the banner and choosing a faction.
##
## User args (after --):
##   --screenshots=<dir>  save PNGs of each stage to <dir>
##   --quit-after-tests   quit when done

const BLACK_BOSS_FIGHT := 15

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
	RunSave.path = "user://test_run_menus.save"
	Settings.has_inspected_piece = true
	Settings.asked_to_share_data = true
	Settings.share_data = false
	# Otherwise leaving a run would replace this scene with the title screen
	get_tree().current_scene = null
	await get_tree().process_frame

	_test_fight_names()
	await _test_leaving()
	await _test_conceding()
	await _test_next_fight()
	await _test_fight_banner()
	await _test_factions()

	RunSave.delete()
	print("TestRunMenus: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_fight_names() -> void:
	var names := range(1, 16).map(GameSetup.fight_name)
	_check(names == ["1-1", "1-2", "1-3", "1-4", "1-5", "2-1", "2-2", "2-3", "2-4", "2-5", "3-1", "3-2", "3-3", "3-4", "3-5"], "fights are numbered by boss")

func _test_leaving() -> void:
	await _open(3)
	_game._on_pause_button_pressed()
	_check(_game.fight_label.is_visible_in_tree() and _game.fight_label.text == "Fight 1-3", "the pause menu has the fight number")
	await _wait(0.4)
	_screenshot("pause")
	_check(_game.exit_button.text == "Save & Exit" and _game.concede_button.visible, "a run can be left or conceded")
	_game.exit_button.pressed.emit()
	await _wait(1.0)
	var main := get_tree().current_scene as Main
	_check(main != null and main.continue_button.visible, "leaving goes to the title screen, which offers to continue")
	main._on_continue_button_pressed()
	await _wait(0.5)
	_game = get_tree().root.get_children().filter(func(n: Node): return n is Game).back()
	_check(_game.fight_number == 3, "continuing goes back to the same fight")
	_check(_banner() == "Fight 1-3, You play as white", "continuing shows the banner again")

func _test_conceding() -> void:
	await _open(2)
	_game._on_pause_button_pressed()
	_game.concede_button.pressed.emit()
	await _wait(0.4)
	_screenshot("concede")
	_check(_game.concede_modal.visible and not _game.pause_menu.visible and not _game._run_over, "conceding asks first")
	_check(not _game.hud.visible, "the gear is hidden behind the question")
	BackButton._go_back()
	await _wait(0.3)
	_check(_game.pause_menu.visible and not _game.concede_modal.visible, "going back returns to the pause menu")
	_game.concede_button.pressed.emit()
	_game._record.moves.append(_game.board.b.get_available_moves()[0])
	_press("ConfirmButton")
	await _wait(0.6)
	_check(_game.replay_panel.visible and RunSave.read() == null, "confirming ends the run")
	_game._open_pause_menu()
	_check(_game.exit_button.text == "Exit" and not _game.concede_button.visible, "a conceded run can't be saved or conceded again")
	_game._close_pause_menu()
	_game.replay_panel.closed.emit()
	await _wait(0.6)
	_check(_game.run_summary.visible and _game.run_summary._subtitle.text == "Conceded on fight 1-2", "the summary has the fight number")

func _test_next_fight() -> void:
	for fight: int in [3, 4, 5]:
		await _open(fight)
		_game._advance_after_win()
		await _wait(1.2)
		var expected: String = {3: "Next Fight: 1-4", 4: "Next Fight: 1-5 Boss", 5: "Next Fight: 2-1"}[fight]
		_check(_game.reward_select_ui._next_fight_label.text == expected, "upgrades after fight %d say %s" % [fight, expected])
		_screenshot("upgrades_%d" % fight)
	_game._open_pause_menu()
	_check(_game.fight_label.text == "Next Fight: 2-1", "the pause menu has the next fight while choosing an upgrade")
	_game.concede_button.pressed.emit()
	_press("ConfirmButton")
	await _wait(0.4)
	_check(_game.run_summary.visible and not _game.reward_select_ui.visible, "a run can be conceded while choosing an upgrade")

func _test_fight_banner() -> void:
	await _open(BLACK_BOSS_FIGHT - 1)
	_check(_banner() == "Fight 3-4, You play as white", "each fight starts with its number and side")
	_game._clear_board()
	_game.fight_number = BLACK_BOSS_FIGHT
	_game.recreate_board()
	await _wait(0.8)
	_check(_banner() == "Fight 3-5 Boss, You play as black", "bosses and playing as black are pointed out")
	_screenshot("banner")
	await _wait(2.5)
	_check(not _game.fight_banner.visible, "the banner goes away by itself")
	_screenshot("boss")
	Team.player_is_white = true

func _test_factions() -> void:
	_game.queue_free()
	await _wait(0.1)
	var creation: Node = load("res://frontend/ui/game_creation.tscn").instantiate()
	get_tree().root.add_child(creation)
	creation.faction_idx = 0
	creation._on_faction_changed(true)
	await _wait(0.5)
	var center := get_viewport().get_visible_rect().size.x / 2.0
	var y := get_viewport().get_visible_rect().size.y * 0.45
	await _swipe(Vector2(center + 650, y), 0)
	_check(creation.faction_idx == 1, "tapping the next faction chooses it")
	await _swipe(Vector2(center - 650, y), 0)
	_check(creation.faction_idx == 0, "tapping the previous one goes back")
	await _swipe(Vector2(center - 650, y), 0)
	_check(creation.faction_idx == 0, "tapping where there's no faction does nothing")
	await _swipe(Vector2(center, y), -150)
	_check(creation.faction_idx == 1, "a short swipe moves one faction")
	await _swipe(Vector2(center, y), 50)
	_check(creation.faction_idx == 1, "a tiny swipe snaps back")
	await _swipe(Vector2(center, y), 150)
	_check(creation.faction_idx == 0, "a short swipe goes back too")
	await _swipe(Vector2(center, y), 150)
	_check(creation.faction_idx == 0, "swiping past the first one stays there")
	creation.queue_free()

func _swipe(from: Vector2, distance: float) -> void:
	_mouse_button(from, true)
	for i in 5:
		var motion := InputEventMouseMotion.new()
		motion.position = from + Vector2(distance * (i + 1) / 5.0, 0)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion, true)
	_mouse_button(from + Vector2(distance, 0), false)
	await _wait(0.5)

func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pos
	get_viewport().push_input(event, true)

func _banner() -> String:
	if not _game.fight_banner.is_visible_in_tree():
		return ""
	return "%s, %s" % [_game.get_node("%BannerFightLabel").text, _game.get_node("%SideLabel").text]

func _press(button_name: String) -> void:
	(_game.concede_modal.find_child(button_name) as Button).pressed.emit()

func _open(fight_number: int) -> void:
	if is_instance_valid(_game):
		_game.queue_free()
		await _wait(0.1)
		GameCamera._instance = null
	Team.player_is_white = true
	var setup := GameSetup.new()
	setup.difficulty = Config.difficulties[0]
	setup.faction = Config.factions[0]
	setup.piece_types = Config.factions[0].piece_types.duplicate()
	setup.enemy_credits = 500
	var save := RunSave.new()
	save.game_setup = setup
	save.fight_number = fight_number
	save.stats = RunStats.new()
	save.player_is_white = true
	_game = load("res://frontend/game.tscn").instantiate()
	get_tree().root.add_child(_game)
	_game.init_with_save(save)
	await _wait(1.5)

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
	get_viewport().get_texture().get_image().save_png(_screenshot_dir.path_join("menus_%s.png" % stage))
