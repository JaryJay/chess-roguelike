extends Node

## Taps and drags pieces in the real game scene to check moving, premoving and conceding.
##
## User args (after --):
##   --quit-after-tests   quit when done

const SPAWN_TIME := 2.5
const GRID := """
k..r....
........
........
........
........
.R......
P.......
.......K"""

var _game: Game
var _grid_helper := TestAI.new()
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	Bosses.load_bosses()
	RunSave.path = "user://test_moving.save"
	# Keeps the run from writing to the player's own settings file
	Settings.has_inspected_piece = true
	Settings.premoving_enabled = true

	await _test_moving_while_spawning()
	await _test_failed_premove()
	await _test_cancelling_premove()
	await _test_drag()
	await _test_drag_through_reply()
	await _test_drag_promotion()
	await _test_conceding_while_thinking()

	_game.queue_free()
	_grid_helper.free()
	RunSave.delete()
	print("TestMoving: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_moving_while_spawning() -> void:
	await _open(GRID, 0.1)
	_tap(Vector2i(0, 6))
	_tap(Vector2i(0, 5))
	await _wait(SPAWN_TIME)
	_check(_is_at_home(Vector2i(0, 5)), "a piece moved while the board appears ends on its new square")

func _test_failed_premove() -> void:
	await _open(GRID)
	await _play_rook()
	_tap(Vector2i(1, 4))
	_tap(Vector2i(1, 1))
	_check(_board().premove_action != null, "a premove is set")
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 7))
	await _wait(0.4)
	_check(_board().premove_action == null and _board().selected_piece_node == null, "an illegal premove leaves nothing selected")
	_tap(Vector2i(1, 7))
	_check(_board().b.team_to_move == Team.PLAYER, "the next tap doesn't move the premoved piece")

func _test_cancelling_premove() -> void:
	for target: Vector2i in [Vector2i(5, 3), Vector2i(3, 0), Vector2i(0, 6), Vector2i(-1, 3)]:
		await _open(GRID)
		await _play_rook()
		_tap(Vector2i(0, 6))
		_tap(Vector2i(0, 5))
		_check(_board().premove_action != null, "a premove is set")
		_tap(target)
		_check(_board().premove_action == null, "tapping %v cancels the premove" % target)
		_enemy_plays(Vector2i(3, 0), Vector2i(3, 3))
		await _wait(0.3)
		_check(_board().b.team_to_move == Team.PLAYER, "a cancelled premove isn't played")

func _test_drag() -> void:
	await _open(GRID)
	var node := _node_at(Vector2i(1, 5))
	var start := node.position
	_button(_screen(Vector2i(1, 5)), true)
	_motion(_screen(Vector2i(1, 1)))
	var dropped := node.position
	_button(_screen(Vector2i(1, 1)), false)
	_check(node.position == dropped and node.position.distance_to(start) > 50.0, "a dropped piece stays where it was let go")
	await _wait(0.4)
	_check(_is_at_home(Vector2i(1, 1)), "a dropped piece settles on its square")

	await _open(GRID)
	node = _node_at(Vector2i(1, 5))
	_button(_screen(Vector2i(1, 5)), true)
	_motion(_screen(Vector2i(4, 2)))
	_button(_screen(Vector2i(4, 2)), false)
	_check(_is_at_home(Vector2i(1, 5)), "an illegal drop puts the piece back")

func _test_drag_through_reply() -> void:
	await _open(GRID)
	await _play_rook()
	_button(_screen(Vector2i(0, 6)), true)
	_motion(_screen(Vector2i(0, 5)))
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 3))
	_button(_screen(Vector2i(0, 5)), false)
	await _wait(0.4)
	_check(_board().b.piece_map.has_piece(Vector2i(0, 5)) and _is_at_home(Vector2i(0, 5)), "a drag carries on through the enemy's move")

	await _open(GRID)
	_tap(Vector2i(0, 6))
	_tap(Vector2i(0, 5))
	_button(_screen(Vector2i(1, 5)), true)
	_motion(_screen(Vector2i(2, 4)))
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 5))
	_button(_screen(Vector2i(2, 4)), false)
	await _wait(0.4)
	_check(_is_at_home(Vector2i(1, 5)), "an illegal drop after the enemy's move puts the piece back")

	await _open("""
k..r....
........
........
........
........
...R....
P.......
.......K""")
	_tap(Vector2i(0, 6))
	_tap(Vector2i(0, 5))
	_button(_screen(Vector2i(3, 5)), true)
	_motion(_screen(Vector2i(4, 4)))
	_enemy_plays(Vector2i(3, 0), Vector2i(3, 5))
	_motion(_screen(Vector2i(5, 4)))
	_button(_screen(Vector2i(5, 4)), false)
	await _wait(0.4)
	_check(_board().selected_piece_node == null and _is_at_home(Vector2i(3, 5)), "a dragged piece can be captured")

func _test_drag_promotion() -> void:
	const PROMOTION_GRID := """
.......k
P.......
........
........
........
........
........
K......."""
	for cancel: bool in [true, false]:
		await _open(PROMOTION_GRID)
		_button(_screen(Vector2i(0, 1)), true)
		_motion(_screen(Vector2i(0, 0)))
		_button(_screen(Vector2i(0, 0)), false)
		_check(_board().promotion_ui.visible, "dragging to the last row asks for a promotion")
		_check(_node_at(Vector2i(0, 1)).position == _board().tile_nodes.get_tile_node(Vector2i(0, 0)).position, "the pawn waits on the promotion square")
		if cancel:
			_board()._on_promotion_ui_cancelled()
			_check(_is_at_home(Vector2i(0, 1)), "cancelling puts the pawn back")
		else:
			_board()._on_promotion_ui_promotion_chosen(Piece.Type.QUEEN)
			await _wait(0.4)
			_check(_is_at_home(Vector2i(0, 0)), "the promoted piece is on its square")

func _test_conceding_while_thinking() -> void:
	var setup := GameSetup.new()
	setup.difficulty = Config.difficulties[-1]
	setup.classic_mode = true
	var board := PiecesGenerator.populate_classic_board(TilesGenerator.generate_classic_board())
	board.team_to_move = Team.ENEMY_AI
	await _open_board(board, SPAWN_TIME + 0.1, setup)
	_check(_board().ai_thread2._is_thinking, "the enemy is thinking")
	var start := Time.get_ticks_msec()
	_game._on_confirm_concede_button_pressed()
	await get_tree().process_frame
	await get_tree().process_frame
	var elapsed := Time.get_ticks_msec() - start
	print("Conceding took %d ms" % elapsed)
	_check(elapsed < 200, "conceding doesn't wait for the enemy")
	_check(_game.run_summary.visible, "conceding shows the summary")

func _play_rook() -> void:
	_tap(Vector2i(1, 5))
	_tap(Vector2i(1, 4))
	_check(_board().b.team_to_move == Team.ENEMY_AI, "played the rook")
	# Its answer is ignored, but it can't be asked again until it's done
	while _board().ai_thread2._is_thinking:
		await get_tree().process_frame

func _enemy_plays(from: Vector2i, to: Vector2i) -> void:
	for move: Move in _board().b.get_available_moves_from(from):
		if move.to == to:
			_board()._on_ai_thread_move_found(move)
			return
	_check(false, "the enemy can play %v to %v" % [from, to])

func _open(grid: String, spawn_time := SPAWN_TIME) -> void:
	await _open_board(_grid_helper.create_board_from_grid(grid), spawn_time)

func _open_board(b: Board, spawn_time: float, setup: GameSetup = null) -> void:
	if _game:
		_game.queue_free()
		await _wait(0.1)
		GameCamera._instance = null
	var save := RunSave.new()
	save.game_setup = setup
	if not setup:
		save.game_setup = GameSetup.new()
		save.game_setup.difficulty = Config.difficulties[0]
		save.game_setup.faction = Config.factions[0]
	save.fight_number = 1
	save.stats = RunStats.new()
	save.player_is_white = true
	save.board = b
	_game = load("res://frontend/game.tscn").instantiate()
	add_child(_game)
	_game.init_with_save(save)
	if not setup:
		_board().ai_thread2.move_found.disconnect(_board()._on_ai_thread_move_found)
	await _wait(spawn_time)

func _board() -> BoardNode:
	return _game.board

func _node_at(pos: Vector2i) -> PieceNode:
	return _board().piece_nodes.get_piece_node_by_pos(pos)

func _is_at_home(pos: Vector2i) -> bool:
	return _node_at(pos).position.is_equal_approx(_board().tile_nodes.get_tile_node(pos).position)

## Works for squares outside the board too
func _screen(pos: Vector2i) -> Vector2:
	var local := (Vector2(pos) - Vector2.ONE * Config.max_board_size * 0.5) * 16
	return get_viewport().get_canvas_transform() * _board().tile_nodes.to_global(local)

func _tap(pos: Vector2i) -> void:
	_button(_screen(pos), true)
	_button(_screen(pos), false)

func _button(screen_pos: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = screen_pos
	get_viewport().push_input(event, true)

func _motion(screen_pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = screen_pos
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
