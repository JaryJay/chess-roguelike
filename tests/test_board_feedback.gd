extends Node

## Plays moves in the real game scene to check the check glow and last move highlight.
##
## User args (after --):
##   --screenshots=<dir>  save PNGs of each stage to <dir>
##   --quit-after-tests   quit when done

const SPAWN_TIME := 2.5

var _game: Game
var _grid_helper := TestAI.new()
var _screenshot_dir: String = ""
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	Bosses.load_bosses()
	RunSave.path = "user://test_feedback.save"
	# Keeps the run from writing to the player's own settings file
	Settings.has_inspected_piece = true
	Settings.premoving_enabled = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			_screenshot_dir = arg.trim_prefix("--screenshots=")

	await _test_player_in_check()
	await _test_pinned()
	await _test_king_without_moves()
	await _test_enemy_in_check()
	await _test_last_move()
	await _test_premove()
	await _test_promotion()
	await _test_promotion_lights()
	await _test_promotion_markers()
	await _test_castling()
	await _test_puppeteer()
	await _test_enemy_puppeteer()
	await _test_real_reply()
	await _test_resume_enemy_in_check()
	await _test_new_fight()
	await _test_boss()

	_game.queue_free()
	_grid_helper.free()
	RunSave.delete()
	print("TestBoardFeedback: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

const CHECK_GRID := """
....r..k
........
........
........
........
R.......
P.......
....K..."""

func _test_player_in_check() -> void:
	await _open(CHECK_GRID)
	_check(_lit_at(Vector2i(4, 7)), "a resumed fight shows the player's check")
	_check(_highlighted().is_empty(), "a resumed fight has no last move")
	_screenshot("player_in_check")
	await _wait(0.2)

	_tap(Vector2i(0, 6))
	_check(await _starts_warning(Vector2i(4, 0)), "tapping a blocked piece points out the attacker")
	_check(_is_warning(Vector2i(4, 7)), "tapping a blocked piece points out the king")
	await _wait(0.08)
	_screenshot("blocked_tap")
	await _wait(1.0)
	_check(not _is_warning(Vector2i(4, 0)), "the warning ends")
	_check(_lit_at(Vector2i(4, 7)), "the glow outlasts the warning")

	_tap(Vector2i(0, 5))
	await _wait(0.12)
	_check(not _is_warning(Vector2i(4, 0)), "a piece that can block the check gives no warning")
	_screenshot("glow_with_move_markers")
	_tap(Vector2i(4, 5))
	await _wait(0.5)
	_check(not _is_lit(), "blocking the check clears the glow")

const PIN_GRID := """
....r..k
........
........
........
........
........
....N...
....K..."""

func _test_pinned() -> void:
	await _open(PIN_GRID)
	_check(not _is_lit(), "a pin alone doesn't light the king")
	_tap(Vector2i(4, 6))
	_check(await _starts_warning(Vector2i(4, 0)), "tapping a pinned piece points out the attacker")
	_check(_board().check_glow.modulate.a > 0.0, "tapping a pinned piece flashes the king")
	await _wait(0.08)
	_screenshot("pinned_tap")
	await _wait(1.0)
	_check(is_zero_approx(_board().check_glow.modulate.a), "the flash fades out without a check")

func _test_king_without_moves() -> void:
	await _open("""
k.......
........
........
........
........
P.......
......r.
r......K""")
	_tap(Vector2i(7, 7))
	await _wait(0.12)
	_check(not _is_warning(Vector2i(6, 6)), "a king that can move gives no warning")

	await _open("""
k.......
........
........
........
........
P.......
.....q..
.......K""")
	_tap(Vector2i(7, 7))
	_check(await _starts_warning(Vector2i(5, 6)), "a king with nowhere safe to go points out the attacker")

func _test_enemy_in_check() -> void:
	await _open("""
...k....
pp......
........
........
........
........
R.......
....K...""")
	_play(Vector2i(0, 6), Vector2i(3, 6))
	await _wait(0.6)
	_check(_lit_at(Vector2i(3, 0)), "checking the enemy lights its king")
	_check(_highlighted() == [Vector2i(0, 6), Vector2i(3, 6)], "the player's move is highlighted")
	_screenshot("enemy_in_check")
	_enemy_plays(Vector2i(3, 0), Vector2i(4, 0))
	await _wait(0.6)
	_check(not _is_lit(), "the glow clears when the enemy escapes")
	_check(_highlighted() == [Vector2i(3, 0), Vector2i(4, 0)], "the enemy's move replaces the highlight")

const QUIET_GRID := """
k..r....
........
........
........
........
.R......
P.......
.......K"""

func _test_last_move() -> void:
	await _open(QUIET_GRID)
	_play(Vector2i(1, 5), Vector2i(1, 4))
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 4))
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(3, 0), Vector2i(3, 4)], "only the latest move stays highlighted")
	_screenshot("last_move")
	_tap(Vector2i(1, 4))
	await _wait(0.4)
	_screenshot("last_move_with_markers")

func _test_premove() -> void:
	await _open(QUIET_GRID)
	_play(Vector2i(1, 5), Vector2i(1, 4))
	await _wait(0.4)
	_tap(Vector2i(0, 6))
	_tap(Vector2i(0, 5))
	await _wait(0.4)
	_check(_board().premove_action != null, "a premove is set")
	_screenshot("premove_and_last_move")
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 3))
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(0, 5), Vector2i(0, 6)], "a played premove becomes the last move")

func _test_promotion() -> void:
	await _open("""
.......k
P.......
........
........
........
........
........
K.......""")
	_tap(Vector2i(0, 1))
	_tap(Vector2i(0, 0))
	await _wait(0.2)
	_check(_highlighted().is_empty(), "nothing is highlighted while choosing a promotion")
	_board()._on_promotion_ui_promotion_chosen(Piece.Type.QUEEN)
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(0, 0), Vector2i(0, 1)], "a promotion is highlighted")
	_check(_lit_at(Vector2i(7, 0)), "promoting with check lights the enemy king")
	_screenshot("promotion")

func _test_promotion_lights() -> void:
	await _open("""
.......k
.p......
........
........
........
........
P..N....
K.......""")
	_check(_lit_promotion_rows().is_empty(), "no promotion square is lit at first")
	_screenshot("promotion_squares_idle")
	_tap(Vector2i(0, 6))
	_check(_lit_promotion_rows() == [0], "tapping a pawn lights the far row")
	await _wait(0.3)
	_screenshot("promotion_squares_lit")
	_tap(Vector2i(1, 1))
	_check(_lit_promotion_rows() == [7], "tapping an enemy pawn lights the near row")
	_check(_board().selected_piece_node == null, "an enemy pawn isn't selected")
	_tap(Vector2i(3, 6))
	_check(_lit_promotion_rows().is_empty(), "tapping a knight turns them off")
	_tap(Vector2i(0, 6))
	_tap(Vector2i(0, 5))
	_check(_lit_promotion_rows().is_empty(), "moving turns them off")
	_tap(Vector2i(0, 5))
	_enemy_plays(Vector2i(1, 1), Vector2i(1, 2))
	_check(_lit_promotion_rows() == [0], "they stay lit for a pawn that's still selected after the enemy moves")
	_tap(Vector2i(5, 3))
	_check(_lit_promotion_rows().is_empty(), "tapping an empty square turns them off")

	# The same for berolinas
	var b := _grid_helper.create_board_from_grid("""
.......k
........
........
........
........
........
........
K.......""")
	b.piece_map.put_piece(Vector2i(2, 6), Piece.new(Piece.Type.BEROLINA, Team.PLAYER, Vector2i(2, 6)))
	b.piece_map.put_piece(Vector2i(4, 1), Piece.new(Piece.Type.BEROLINA, Team.ENEMY_AI, Vector2i(4, 1)))
	await _open_board(b)
	_tap(Vector2i(2, 6))
	_check(_lit_promotion_rows() == [0], "tapping a berolina lights the far row")
	_tap(Vector2i(4, 1))
	_check(_lit_promotion_rows() == [7], "tapping an enemy berolina lights the near row")

func _test_promotion_markers() -> void:
	for type: Piece.Type in [Piece.Type.PAWN, Piece.Type.BEROLINA]:
		var b := _grid_helper.create_board_from_grid("""
.......k
........
........
........
........
........
........
K.......""")
		b.piece_map.put_piece(Vector2i(2, 1), Piece.new(type, Team.PLAYER, Vector2i(2, 1)))
		b.piece_map.put_piece(Vector2i(5, 3), Piece.new(type, Team.PLAYER, Vector2i(5, 3), Piece.MOVED))
		# Pawns capture diagonally, and berolinas straight ahead
		var capture := Vector2i(3, 0) if type == Piece.Type.PAWN else Vector2i(2, 0)
		var step := Vector2i(2, 0) if type == Piece.Type.PAWN else Vector2i(1, 0)
		b.piece_map.put_piece(capture, Piece.new(Piece.Type.KNIGHT, Team.ENEMY_AI, capture))
		await _open_board(b)
		var type_name := Piece.type_to_string(type)
		_tap(Vector2i(2, 1))
		await _wait(0.3)
		_screenshot("promotion_markers_%s" % type_name)
		var tile := _board().tile_nodes.get_tile_node(step)
		_check(tile._special_marker.visible and not tile._move_marker.visible, "a promoting %s move is marked as special" % type_name)
		tile = _board().tile_nodes.get_tile_node(capture)
		_check(tile._special_target_marker.visible and tile._capture_marker.visible, "a promoting %s capture is marked as both" % type_name)
		_tap(Vector2i(5, 3))
		tile = _board().tile_nodes.get_tile_node(Vector2i(5, 2) if type == Piece.Type.PAWN else Vector2i(4, 2))
		_check(tile._move_marker.visible and not tile._special_marker.visible, "a normal %s move isn't" % type_name)

func _lit_promotion_rows() -> Array:
	var rows := {}
	for tile_node: TileNode in _board().tile_nodes.get_all_tile_nodes():
		if tile_node.is_promotion_lit():
			rows[tile_node.pos().y] = true
	return rows.keys()

func _test_castling() -> void:
	await _open("""
.....k..
p.......
........
........
........
........
........
R...K..R""")
	_play(Vector2i(4, 7), Vector2i(6, 7))
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(4, 7), Vector2i(6, 7)], "castling highlights the king's move")
	_check(_lit_at(Vector2i(5, 0)), "the castled rook's check lights the enemy king")

const PUPPET_GRID := """
...k....
...b...p
..J.....
........
........
........
P.......
...R...K"""

func _test_puppeteer() -> void:
	await _open(PUPPET_GRID)
	_tap(Vector2i(2, 2))
	await _wait(0.3)
	_check(_stars() == [Vector2i(3, 1)], "a star marks the enemy that can be moved")
	_screenshot("puppet_targets")
	_tap(Vector2i(3, 1))
	await _wait(0.3)
	_check(_board().b.team_to_move == Team.PLAYER and _stars().size() > 1, "choosing the enemy stars where it can go")
	_screenshot("puppet_moves")
	_tap(Vector2i(2, 3))
	await _wait(0.2)
	_check(_board().b.team_to_move == Team.PLAYER and _stars() == [Vector2i(3, 1)], "tapping elsewhere steps back to the jester")
	_tap(Vector2i(3, 1))
	_tap(Vector2i(4, 2))
	_check(_board().b.team_to_move == Team.ENEMY_AI and _stars().is_empty(), "moving the enemy ends the turn")
	_check(_is_distracted(Vector2i(4, 2)), "the moved enemy looks distracted")
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(3, 1), Vector2i(4, 2)], "the puppet's move is highlighted")
	_check(_lit_at(Vector2i(3, 0)), "the exposed king is lit")
	_screenshot("puppet_moved")

	await _open(PUPPET_GRID)
	_tap(Vector2i(2, 2))
	_tap(Vector2i(3, 1))
	_tap(Vector2i(4, 2))
	_enemy_plays(Vector2i(3, 0), Vector2i(4, 0))
	await _wait(0.75)
	_check(_board().b.team_to_move == Team.PLAYER and _is_distracted(Vector2i(4, 2)), "an instant reply doesn't hide the distraction")
	_screenshot("puppet_after_reply")
	await _wait(1.5)
	_check(not _is_distracted(Vector2i(4, 2)), "the enemy's distraction ends on its own")

func _test_enemy_puppeteer() -> void:
	await _open("""
k.......
........
........
...j....
..R.....
........
P.......
.......K""")
	_play(Vector2i(0, 6), Vector2i(0, 5))
	await _wait(0.4)
	_tap(Vector2i(2, 4))
	_tap(Vector2i(2, 7))
	_check(_board().premove_action != null, "a premove is set on a piece next to the enemy jester")
	for move: Move in _board().b.get_available_moves_from(Vector2i(3, 3)):
		if move.is_puppet() and move.to == Vector2i(4, 4):
			_board()._on_ai_thread_move_found(move)
			break
	await _wait(0.6)
	_check(_highlighted() == [Vector2i(2, 4), Vector2i(4, 4)], "the enemy jester can move the player's rook")
	_check(_board().b.team_to_move == Team.PLAYER and _board().premove_action == null, "being moved cancels the piece's premove")
	_check(_is_distracted(Vector2i(4, 4)), "the moved rook looks distracted")
	_screenshot("distracted")
	_tap(Vector2i(4, 4))
	_check(await _starts_warning(Vector2i(4, 4)), "tapping a distracted piece makes it react")
	_tap(Vector2i(4, 1))
	_check(_board().b.team_to_move == Team.PLAYER, "a distracted piece can't be moved")
	_play(Vector2i(0, 5), Vector2i(0, 4))
	await _wait(1.6)
	_check(not _is_distracted(Vector2i(4, 4)), "the distraction ends after the player's turn")

func _is_distracted(pos: Vector2i) -> bool:
	return _board().piece_nodes.get_piece_node_by_pos(pos)._distracted_marker.visible

func _stars() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for tile_node: TileNode in _board().tile_nodes.get_all_tile_nodes():
		if tile_node._special_marker.visible or tile_node._special_target_marker.visible:
			result.append(tile_node.pos())
	return result

func _test_real_reply() -> void:
	await _open(QUIET_GRID, false)
	_play(Vector2i(1, 5), Vector2i(1, 4))
	var start := Time.get_ticks_msec()
	while _board().b.team_to_move != Team.PLAYER and Time.get_ticks_msec() - start < 20_000:
		await get_tree().process_frame
	print("The AI replied after %d ms" % (Time.get_ticks_msec() - start))
	await _wait(0.6)
	var tiles := _highlighted()
	_check(tiles.size() == 2 and not tiles.has(Vector2i(1, 5)), "the AI's own reply is highlighted")
	_screenshot("real_reply")

func _test_resume_enemy_in_check() -> void:
	var b := _grid_helper.create_board_from_grid("""
...k....
pp......
........
........
........
........
...R....
....K...""")
	b.team_to_move = Team.ENEMY_AI
	await _open_board(b, 1, true, false)
	_check(_lit_at(Vector2i(3, 0)), "a resumed fight shows the enemy's check, as black")
	_screenshot("playing_black")

func _test_new_fight() -> void:
	await _open(CHECK_GRID)
	_play(Vector2i(0, 5), Vector2i(4, 5))
	await _wait(0.3)
	_game._clear_board()
	_game.recreate_board()
	_board().ai_thread2.move_found.disconnect(_board()._on_ai_thread_move_found)
	await _wait(SPAWN_TIME)
	_check(_highlighted().is_empty() and not _is_lit(), "a new fight starts without highlights")

func _test_boss() -> void:
	await _open_board(_grid_helper.create_board_from_grid("""
....k...
pp.p.p..
........
........
........
........
R.......
....K..."""), Game.BOSS_INTERVAL)
	await _wait(3.0)
	_play(Vector2i(0, 6), Vector2i(4, 6))
	await _wait(0.6)
	_check(_lit_at(Vector2i(4, 0)), "a boss in check is lit")
	_screenshot("boss_in_check")

	await _open_board(_grid_helper.create_board_from_grid("""
....k...
.R......
........
........
........
........
R.......
....K..."""), Game.BOSS_INTERVAL)
	await _wait(3.0)
	_play(Vector2i(0, 6), Vector2i(0, 0))
	await _wait(0.4)
	_check(_lit_at(Vector2i(4, 0)), "a checkmated boss is lit")
	_screenshot("boss_checkmate")
	await _wait(1.2)
	_check(not _is_lit(), "the glow leaves with the boss's king")

func _open(grid: String, scripted_enemy := true) -> void:
	await _open_board(_grid_helper.create_board_from_grid(grid), 1, scripted_enemy)

func _open_board(b: Board, fight := 1, scripted_enemy := true, player_is_white := true) -> void:
	if _game:
		_game.queue_free()
		await _wait(0.1)
		GameCamera._instance = null
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[0]
	save.game_setup.faction = Config.factions[0]
	save.game_setup.piece_types = [Piece.Type.QUEEN, Piece.Type.ROOK]
	save.game_setup.enemy_credits = 500
	save.fight_number = fight
	save.stats = RunStats.new()
	save.player_is_white = player_is_white
	save.board = b
	_game = load("res://frontend/game.tscn").instantiate()
	add_child(_game)
	_game.init_with_save(save)
	if scripted_enemy:
		_board().ai_thread2.move_found.disconnect(_board()._on_ai_thread_move_found)
	await _wait(SPAWN_TIME)

func _board() -> BoardNode:
	return _game.board

func _play(from: Vector2i, to: Vector2i) -> void:
	_tap(from)
	_tap(to)
	_check(_board().b.team_to_move == Team.ENEMY_AI, "played %v to %v" % [from, to])

func _enemy_plays(from: Vector2i, to: Vector2i) -> void:
	for move: Move in _board().b.get_available_moves_from(from):
		if move.to == to:
			_board()._on_ai_thread_move_found(move)
			return
	_check(false, "the enemy can play %v to %v" % [from, to])

func _is_lit() -> bool:
	return _board().check_glow.is_lit

func _lit_at(pos: Vector2i) -> bool:
	var glow := _board().check_glow
	return glow.is_lit and is_equal_approx(glow.modulate.a, CheckGlow.LIT_ALPHA) and glow.position == _board().tile_nodes.get_tile_node(pos).position

func _is_warning(pos: Vector2i) -> bool:
	return _board().piece_nodes.get_piece_node_by_pos(pos).visual_pivot.scale != Vector2.ONE

## A slow frame can delay the animation, so this waits for it
func _starts_warning(pos: Vector2i) -> bool:
	for i in 30:
		if _is_warning(pos):
			return true
		await get_tree().process_frame
	return false

## Listed row by row, not from first
func _highlighted() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for tile_node: TileNode in _board().tile_nodes.get_all_tile_nodes():
		if tile_node._is_last_move:
			result.append(tile_node.pos())
	return result

func _tap(pos: Vector2i) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = get_viewport().get_canvas_transform() * _board().tile_nodes.get_tile_node(pos).global_position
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
	var path := _screenshot_dir.path_join("%s.png" % stage)
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
