extends Node

## Presses, holds and drags pieces on a real board to check hold-to-inspect.
##
## User args (after --):
##   --screenshots=<dir>  save PNGs of the open screen to <dir>
##   --quit-after-tests   quit when done

const HOLD_TIME := 1.2

var _board: BoardNode
var _screenshot_dir: String = ""
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	# Keeps the run from writing to the player's own settings file
	Settings.has_inspected_piece = true
	Settings.inspected_pieces = ["berolina", "berserker", "jester"]
	Settings.premoving_enabled = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			_screenshot_dir = arg.trim_prefix("--screenshots=")

	await _test_enemy_piece()
	await _test_capture_target()
	await _test_own_piece()
	await _test_wobble_and_drag()
	await _test_premove_recapture()
	await _test_cancel()
	await _test_stale_premove()
	await _test_closing()
	await _test_king_fits()
	await _test_jester()
	await _test_tiles()

	print("TestInspect: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_enemy_piece() -> void:
	await _open_board()
	_board._select_piece_node(_node_at(Vector2i(3, 5)))
	_press(Vector2i(2, 2))
	await _wait(0.1)
	_check(not _board.inspect_ui.is_open, "a short press doesn't open the screen")
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.BERSERKER, "holding an enemy piece shows it")
	_check(_board.selected_piece_node == _node_at(Vector2i(3, 5)), "inspecting keeps the selection")
	await _screenshot("enemy_berserker")
	_release(Vector2i(2, 2))
	await _wait(0.1)
	_check(_board.inspect_ui.is_open, "the screen stays open after letting go")
	_tap(Vector2i(3, 3))
	await _wait(0.3)
	_check(not _board.inspect_ui.visible, "a tap closes the screen")
	_check(_board.b.team_to_move == Team.PLAYER, "the closing tap doesn't move anything")

func _test_capture_target() -> void:
	await _open_board()
	_board._select_piece_node(_node_at(Vector2i(3, 5)))
	_press(Vector2i(3, 2))
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.BEROLINA, "holding a capturable piece shows it")
	await _wait(0.5)
	_check(_promotion_rows() == [6], "an enemy berolina's diamonds are on the bottom row")
	await _screenshot("enemy_berolina")
	_release(Vector2i(3, 2))
	await _close_screen()
	_check(_board.b.team_to_move == Team.PLAYER, "holding a capturable piece doesn't capture it")
	_press(Vector2i(3, 2))
	_release(Vector2i(4, 4))
	await _wait(0.1)
	_check(_board.b.team_to_move == Team.PLAYER, "sliding off a capturable piece doesn't capture it")
	_tap(Vector2i(3, 2))
	await _wait(0.1)
	_check(_board.b.piece_map.get_piece(Vector2i(3, 2)).type == Piece.Type.ROOK, "tapping a capturable piece captures it")

func _promotion_rows() -> Array:
	var rows := {}
	for tile in _board.inspect_ui._diagram._tiles:
		if tile.is_promotion_lit():
			rows[tile.pos().y] = true
	return rows.keys()

func _test_own_piece() -> void:
	await _open_board()
	_press(Vector2i(5, 6))
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.PAWN, "holding your own piece shows it")
	await _wait(0.5)
	_check(_promotion_rows() == [0], "your pawn's diamonds are on the top row")
	await _screenshot("own_pawn")
	_move(Vector2i(5, 4))
	_release(Vector2i(5, 4))
	await _wait(0.1)
	_check(_board.b.piece_map.has_piece(Vector2i(5, 6)), "moving the finger after inspecting doesn't drag")

func _test_wobble_and_drag() -> void:
	await _open_board()
	var start := _screen(Vector2i(5, 6))
	_mouse_button(start, true)
	_mouse_motion(start + Vector2(12, 8))
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.PAWN, "a wobbly finger still inspects")
	_mouse_button(start + Vector2(12, 8), false)
	await _close_screen()
	var node := _node_at(Vector2i(5, 6))
	_check(node.position == node.calculate_target_position() and not node.is_dragging(), "the wobbled piece is back in place")

	_press(Vector2i(5, 6))
	_move(Vector2i(5, 5))
	await _wait(HOLD_TIME)
	_check(not _board.inspect_ui.is_open, "a slow drag doesn't inspect")
	_release(Vector2i(5, 5))
	await _wait(0.1)
	_check(_board.b.piece_map.has_piece(Vector2i(5, 5)), "a slow drag still moves the piece")

func _test_premove_recapture() -> void:
	await _open_board()
	_board.b.team_to_move = Team.ENEMY_AI
	_board._select_piece_node(_node_at(Vector2i(3, 5)))
	_press(Vector2i(3, 6))
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.KNIGHT, "holding a defended piece shows it")
	await _wait(0.5)
	_check(_promotion_rows().is_empty(), "a knight has no diamonds")
	_release(Vector2i(3, 6))
	await _close_screen()
	_check(_board.premove_action == null, "holding a defended piece doesn't premove")
	_tap(Vector2i(3, 6))
	await _wait(0.1)
	_check(_board.premove_action != null, "tapping a defended piece premoves")

func _test_cancel() -> void:
	await _open_board()
	_press(Vector2i(2, 2))
	await _wait(HOLD_TIME)
	_board.cancel_pointer()
	await _wait(0.3)
	_check(not _board.inspect_ui.is_open, "opening settings closes the screen")
	_release(Vector2i(2, 2))

func _test_stale_premove() -> void:
	await _open_board()
	_board.b.team_to_move = Team.ENEMY_AI
	_board._set_premove(_node_at(Vector2i(5, 6)), Vector2i(5, 5))
	_board._select_piece_node(_node_at(Vector2i(3, 5)))
	_press(Vector2i(3, 2))
	# The AI's move comes in while the finger is down
	_board.b.team_to_move = Team.PLAYER
	_board.end_ai_turn()
	_release(Vector2i(3, 2))
	await _wait(0.1)
	_check(_board.b.piece_map.get_piece(Vector2i(3, 2)).type == Piece.Type.ROOK, "a press held through the AI's move still captures")
	_check(_board.premove_action == null, "moving on release drops the old premove")

func _test_closing() -> void:
	await _open_board()
	_board.inspect_ui.open(Piece.Type.QUEEN)
	await _wait(0.1)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = _screen(Vector2i(4, 4))
	get_viewport().push_input(wheel, true)
	_check(_board.inspect_ui.is_open, "scrolling doesn't close the screen")
	_tap(Vector2i(4, 4))
	_tap(Vector2i(3, 5))
	_check(_board.selected_piece_node == _node_at(Vector2i(3, 5)), "a tap works while the screen fades out")
	await _wait(0.3)

func _test_king_fits() -> void:
	await _open_board()
	_board.inspect_ui.open(Piece.Type.KING, Team.ENEMY_AI)
	await _wait(HOLD_TIME)
	await _screenshot("king")
	var sprite: Sprite2D = _board.inspect_ui.get_node("%PieceSprite")
	_check((sprite.get_global_transform_with_canvas() * sprite.get_rect()).position.y > 0.0, "the king fits on the screen")

func _test_jester() -> void:
	await _open_board()
	_board.inspect_ui.open(Piece.Type.JESTER)
	await _wait(1.0)
	_check(_board.inspect_ui._legend.get_child_count() == 2 and not _board.inspect_ui._notes_label.text.is_empty(), "the jester's special move is explained")
	await _screenshot("jester")

func _test_tiles() -> void:
	await _open_board()
	_board._select_piece_node(_node_at(Vector2i(5, 6)))
	_press(Vector2i(5, 5))
	await _wait(HOLD_TIME)
	_check(_board.inspect_ui.is_open and _board.inspect_ui.is_showing_tile, "holding an empty tile shows it")
	_check(_board.inspect_ui._name_label.text == "Tile", "an ordinary tile says so")
	await _wait(0.5)
	await _screenshot("plain_tile")
	_release(Vector2i(5, 5))
	await _wait(0.1)
	_check(_board.b.piece_map.has_piece(Vector2i(5, 6)), "holding a tile you could move to doesn't move there")
	_check(_board.selected_piece_node == _node_at(Vector2i(5, 6)), "inspecting a tile keeps the selection")
	await _close_screen()

	for entry: Array in [[Vector2i(0, 0), "Your"], [Vector2i(1, 7), "Enemy"]]:
		_press(entry[0])
		await _wait(HOLD_TIME)
		_check(_board.inspect_ui._name_label.text == "Promotion tile" and _board.inspect_ui._notes_label.text.begins_with(entry[1]), "the promotion tile at %v says whose it is" % entry[0])
		await _wait(0.5)
		await _screenshot("promotion_tile_%s" % entry[1].to_lower())
		_release(entry[0])
		await _close_screen()

	_press(Vector2i(5, 6))
	await _wait(HOLD_TIME)
	_check(_shown_type() == Piece.Type.PAWN and _board.inspect_ui._moves.visible and _board.inspect_ui._piece_sprite.visible, "a piece still shows its moves after a tile")
	await _wait(0.5)
	await _screenshot("pawn_after_tile")
	_release(Vector2i(5, 6))
	await _close_screen()

	_press(Vector2i(5, 5))
	_release(Vector2i(4, 4))
	await _wait(0.1)
	_check(_board.b.piece_map.has_piece(Vector2i(5, 6)), "sliding off a tile doesn't move there")
	if _board.selected_piece_node == null:
		_tap(Vector2i(5, 6))
	_tap(Vector2i(5, 5))
	await _wait(0.1)
	_check(_board.b.piece_map.has_piece(Vector2i(5, 5)), "tapping a tile still moves there")

func _open_board() -> void:
	if _board:
		_board.queue_free()
		await _wait(0.05)
		remove_child(GameCamera.get_instance())
		GameCamera._instance = null
	add_child(load("res://frontend/camera/game_camera.tscn").instantiate())
	_board = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(_board)
	# The AI never answers, so the position stays put
	_board.ai_thread2.init(DumbAI.new())
	_board.ai_thread2.process_mode = Node.PROCESS_MODE_DISABLED
	var b := Board.new()
	var tiles: Array[Vector2i] = []
	for y in 8:
		for x in 8:
			tiles.append(Vector2i(x, y))
	b.tile_map.set_tiles(tiles)
	for entry: Array in [
		[Piece.Type.KING, Team.ENEMY_AI, Vector2i(7, 0)],
		[Piece.Type.BERSERKER, Team.ENEMY_AI, Vector2i(2, 2)],
		[Piece.Type.BEROLINA, Team.ENEMY_AI, Vector2i(3, 2)],
		[Piece.Type.KING, Team.PLAYER, Vector2i(0, 7)],
		[Piece.Type.ROOK, Team.PLAYER, Vector2i(3, 5)],
		[Piece.Type.KNIGHT, Team.PLAYER, Vector2i(3, 6)],
		[Piece.Type.PAWN, Team.PLAYER, Vector2i(5, 6)],
	]:
		b.piece_map.put_piece(entry[2], Piece.new(entry[0], entry[1], entry[2]))
	b.team_to_move = Team.PLAYER
	_board.b = b
	_board._create_board_ui()
	_board.state = BoardNode.BoardNodeState.INITIALIZED
	# Pieces drop in one after another
	await _wait(2.5)

func _close_screen() -> void:
	_tap(Vector2i(0, 0))
	await _wait(0.3)

func _node_at(pos: Vector2i) -> PieceNode:
	return _board.piece_nodes.get_piece_node_by_pos(pos)

func _shown_type() -> Piece.Type:
	if not _board.inspect_ui.is_open:
		return Piece.Type.UNSET
	return _board.inspect_ui.shown_type

func _screen(pos: Vector2i) -> Vector2:
	return get_viewport().get_canvas_transform() * _board.tile_nodes.get_tile_node(pos).global_position

func _press(pos: Vector2i) -> void:
	_mouse_button(_screen(pos), true)

func _release(pos: Vector2i) -> void:
	_mouse_button(_screen(pos), false)

func _tap(pos: Vector2i) -> void:
	_press(pos)
	_release(pos)

func _move(pos: Vector2i) -> void:
	_mouse_motion(_screen(pos))

func _mouse_button(screen_pos: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = screen_pos
	get_viewport().push_input(event, true)

func _mouse_motion(screen_pos: Vector2) -> void:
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

func _screenshot(stage: String) -> void:
	if _screenshot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := _screenshot_dir.path_join("%s.png" % stage)
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
