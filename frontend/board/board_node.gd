class_name BoardNode extends Node2D

signal game_over(game_result: Match.Result)
signal move_performed(mover_team: Team, move: Move, board_after: Board)
signal boss_checkmate_complete
signal boss_intro_finished

enum BoardNodeState {
	NOT_INITIALIZED,
	INITIALIZED,
}
enum InputState {
	NONE,
	CHOOSING_PROMOTION,
	DRAGGING,
	INTRO,
}

const DRAG_THRESHOLD := 4.0
## Fingers wobble, so a hold tolerates more movement than a drag needs to start
const HOLD_SLOP := 30.0

@export var ai_vs_ai_mode: bool

@onready var tile_nodes: TileNodes = $TileNodes
@onready var check_glow: CheckGlow = $CheckGlow
@onready var piece_nodes: PieceNodes = $PieceNodes
@onready var ai_thread1: AIThread = $AIThread1
@onready var ai_thread2: AIThread = $AIThread2
@onready var promotion_ui: PromotionUI = $CanvasLayer/PromotionUI
@onready var inspect_ui: InspectUI = $InspectUI
@onready var _inspect_hint: Label = $HintLayer/InspectHint
@onready var _hold_timer: Timer = $HoldTimer
var b: Board
var player_team: Team = Team.PLAYER
var state: BoardNodeState = BoardNodeState.NOT_INITIALIZED
var input_state: InputState = InputState.NONE
var selected_piece_node: PieceNode = null
## The enemy that the selected puppeteer is about to move
var _puppet_node: PieceNode = null
var temp_move_action: MoveAction = null
var premove_action: MoveAction = null
var _pointer_down: bool = false
var _pointer_start_pos: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _drag_piece_node: PieceNode = null
var _press_piece_node: PieceNode = null
var _pending_premove_execute: bool = false
var _held_piece: Piece = null
## Only for tiles without a piece
var _held_tile: TileNode = null
var _threat_glows: Array[CheckGlow] = []
## A tap that waits for the release, so that holding can inspect instead
var _tap_on_release: bool = false
var is_boss_fight: bool = false
## Pieces can still be inspected, but not moved
var is_replaying: bool = false
var _panel_width: float = 0.0

func _ready() -> void:
	get_viewport().size_changed.connect(func() -> void:
		if state == BoardNodeState.INITIALIZED:
			_fit_camera_to_board(_panel_width))

## Generates a new board unless given one to continue from
func init_with_game_setup(game_setup: GameSetup, saved_board: Board = null) -> void:
	assert(Config.loaded, "Config not loaded!")
	if ai_vs_ai_mode:
		ai_thread1.init(ABSearchAIV4.new())
		ai_thread2.init(ABSearchAIV5.new())
		init_randomly()
		return

	is_boss_fight = game_setup.is_boss_fight
	_reset_board_state()

	var difficulty := game_setup.difficulty
	var randomness_multiplier := 1.0
	if is_boss_fight:
		randomness_multiplier = Bosses.get_boss(game_setup.boss_index).eval_randomness_multiplier
	var ai := ABSearchAIV5.new(difficulty.max_states, difficulty.eval_randomness * randomness_multiplier)
	ai.max_depth = difficulty.max_depth
	ai.careless_chance = difficulty.careless_chance * randomness_multiplier
	ai.sees_draws = difficulty.sees_draws
	ai_thread2.init(ai)
	b = saved_board if saved_board else _generate_board(game_setup)

	promotion_ui.update_icons()
	_create_board_ui()
	state = BoardNodeState.INITIALIZED
	if is_boss_fight:
		_play_boss_intro()
	elif _starts_without_player():
		_start_ai_turn_after_spawn()

func _generate_board(game_setup: GameSetup) -> Board:
	var board: Board
	if game_setup.is_boss_fight:
		var boss_data := Bosses.get_boss(game_setup.boss_index)
		var boss_credits := int(game_setup.enemy_credits * boss_data.enemy_credits_multiplier)
		var enemy_types := PiecesGenerator.generate_piece_types(boss_credits)
		board = TilesGenerator.generate_boss_board(_count_pieces(game_setup.piece_types, enemy_types))
		board.rules = RuleSet.new(game_setup.relics)
		board = PiecesGenerator.populate_board(board, game_setup.piece_types, enemy_types)
	elif game_setup.classic_mode:
		board = TilesGenerator.generate_classic_board()
		board = PiecesGenerator.populate_classic_board(board)
	else:
		var enemy_types := PiecesGenerator.generate_piece_types(game_setup.enemy_credits)
		board = TilesGenerator.generate_board(_count_pieces(game_setup.piece_types, enemy_types))
		board.rules = RuleSet.new(game_setup.relics)
		board = PiecesGenerator.populate_board(board, game_setup.piece_types, enemy_types)
	board.team_to_move = Team.white()
	return board

# A continued match can already be over, if the game was closed before its result was handled
func _starts_without_player() -> bool:
	return b.team_to_move != player_team or b.is_match_over()

func _count_pieces(player_types: Array[Piece.Type], enemy_types: Array[Piece.Type]) -> int:
	return player_types.size() + enemy_types.size() + 2 # The kings

func init_randomly() -> void:
	assert(is_node_ready(), "BoardNode is not added to the tree")
	_reset_board_state()
	
	# Generate board with tiles and pieces
	var player_types := PiecesGenerator.generate_piece_types(1150)
	var enemy_types := PiecesGenerator.generate_piece_types(1150)
	b = TilesGenerator.generate_board(_count_pieces(player_types, enemy_types))
	b = PiecesGenerator.populate_board(b, player_types, enemy_types)
	
	_create_board_ui()
	state = BoardNodeState.INITIALIZED

	# Trigger AI's first move
	if ai_vs_ai_mode:
		_trigger_ai_move()

# Presses arrive here only if no Control claimed them, so anything drawn over the board blocks it.
# Touches are covered by Godot's mouse emulation.
func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		_on_pressed(button.position)

# A press that started on the board is followed to its end, even over the UI
func _input(event: InputEvent) -> void:
	if not _pointer_down:
		return
	if event is InputEventMouseMotion:
		_handle_pointer_motion(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if event.canceled:
			cancel_pointer()
		else:
			_on_released(event.position)

func _on_pressed(screen_pos: Vector2) -> void:
	if ai_vs_ai_mode or state != BoardNodeState.INITIALIZED or _pointer_down:
		return
	if input_state == InputState.INTRO or (b.is_match_over() and not is_replaying):
		return
	var board_pos := tile_nodes.world_pos_to_board_pos(_screen_to_world(screen_pos))
	if not tile_nodes.has_tile_node(board_pos):
		_clear_premove()
		return
	get_viewport().set_input_as_handled()
	_pointer_down = true
	_pointer_start_pos = screen_pos
	_is_dragging = false
	tile_nodes.get_tile_node(board_pos).animate_flash(1.1)
	if b.piece_map.has_piece(board_pos):
		_held_piece = b.piece_map.get_piece(board_pos)
		_hold_timer.start()
		if is_replaying:
			return
		if not _tap_only_selects(board_pos):
			_tap_on_release = true
			return
	else:
		_held_tile = tile_nodes.get_tile_node(board_pos)
		_hold_timer.start()
		_tap_on_release = not is_replaying
		return
	var pressed_piece := _get_player_piece_at_world_pos(_screen_to_world(screen_pos))
	_on_square_tapped(board_pos)
	# Only a press that left its own piece selected can turn into a drag, never one that moved
	# something or opened the promotion picker
	_press_piece_node = pressed_piece if pressed_piece and pressed_piece == selected_piece_node else null

func _on_released(screen_pos: Vector2) -> void:
	if _is_dragging:
		_finish_drag(_screen_to_world(screen_pos))
		get_viewport().set_input_as_handled()
	elif _tap_on_release and not b.is_match_over():
		var board_pos := tile_nodes.world_pos_to_board_pos(_screen_to_world(screen_pos))
		if board_pos == tile_nodes.world_pos_to_board_pos(_screen_to_world(_pointer_start_pos)):
			_on_square_tapped(board_pos)
	_reset_pointer()

func _tap_only_selects(board_pos: Vector2i) -> bool:
	if b.piece_map.get_piece(board_pos).team != player_team:
		return false
	# Premoving onto your own piece plans a recapture
	return not (selected_piece_node and b.team_to_move != player_team and Settings.premoving_enabled
		and selected_piece_node.piece().pos != board_pos and _can_premove_to(selected_piece_node, board_pos))

func _on_hold_timer_timeout() -> void:
	if not _pointer_down or not (_held_piece or _held_tile) or (b.is_match_over() and not is_replaying):
		return
	var piece := _held_piece
	var tile := _held_tile
	_abort_drag(true)
	_reset_pointer()
	# Letting go of the pointer may have played a premove that ended the match
	if b.is_match_over() and not is_replaying:
		return
	if tile:
		inspect_ui.open_tile(tile, _get_promoting_team(tile.pos()))
		Settings.save_has_inspected_tile()
	else:
		inspect_ui.open(piece.type, piece.team, piece.team.is_white(), b.rules)
		if not Settings.has_inspected_piece:
			Settings.save_has_inspected_piece()
	_update_inspect_hint()

## The team whose pawns promote here, or null
func _get_promoting_team(pos: Vector2i) -> Team:
	for team: Team in [Team.PLAYER, Team.ENEMY_AI]:
		if b.tile_map.is_promotion_tile(pos, team):
			return team
	return null

## Teaches holding pieces first, then promotion squares, then holding tiles, then pieces that players won't know from normal chess
func _update_inspect_hint() -> void:
	_inspect_hint.hide()
	_set_promotion_pulse(false)
	if ai_vs_ai_mode:
		return
	if not Settings.has_inspected_piece:
		_inspect_hint.text = "Hold any piece to see how it moves"
		_inspect_hint.show()
		return
	var promoting := b.piece_map.get_all_pieces().filter(func(p: Piece): return PieceRules.get_rule(p.type).can_promote)
	if not Settings.knows_promotion and not promoting.is_empty():
		var has_pawn := promoting.any(func(p: Piece): return p.type == Piece.Type.PAWN)
		var has_berolina := promoting.any(func(p: Piece): return p.type == Piece.Type.BEROLINA)
		var who := "Pawns and berolinas" if has_pawn and has_berolina else "Pawns" if has_pawn else "Berolinas"
		# The first line is short because it can be next to the board
		_inspect_hint.text = "%s promote\non gold diamonds. Hold one to learn more." % who
		_inspect_hint.show()
		_set_promotion_pulse(true)
		return
	if not Settings.has_inspected_tile:
		_inspect_hint.text = "Hold any tile to see what it does"
		_inspect_hint.show()
		return
	for piece in b.piece_map.get_all_pieces():
		if piece.type not in Piece.NORMAL_CHESS_TYPES and Piece.TYPE_TO_STRING[piece.type] not in Settings.inspected_pieces:
			_inspect_hint.text = "New piece: %s\nHold it to see how it moves" % PieceIcon.display_name_for(piece.type)
			_inspect_hint.show()
			return

func _set_promotion_pulse(is_pulsing: bool) -> void:
	for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
		tile_node.set_promotion_pulse(is_pulsing)

func _cancel_hold() -> void:
	_hold_timer.stop()
	_held_piece = null
	_held_tile = null
	_tap_on_release = false

## Puts back a held piece, for when a panel opens mid-drag
func cancel_pointer() -> void:
	inspect_ui.close()
	if _pointer_down:
		_abort_drag(true)
		_reset_pointer()

func _reset_pointer() -> void:
	_pointer_down = false
	_is_dragging = false
	_press_piece_node = null
	_cancel_hold()
	if _pending_premove_execute:
		_pending_premove_execute = false
		# The release may have made the player's move already
		if b.team_to_move != player_team or input_state == InputState.CHOOSING_PROMOTION:
			_clear_premove()
		else:
			_try_execute_premove()

func _handle_pointer_motion(screen_pos: Vector2) -> void:
	if screen_pos.distance_to(_pointer_start_pos) > HOLD_SLOP:
		_hold_timer.stop()
	if not is_instance_valid(_press_piece_node) or _press_piece_node.is_moving():
		return
	
	if not _is_dragging:
		if screen_pos.distance_to(_pointer_start_pos) < DRAG_THRESHOLD:
			return
		if _press_piece_node != selected_piece_node:
			return
		_start_drag()
	
	var world_pos := _screen_to_world(screen_pos)
	var local_pos := piece_nodes.to_local(world_pos)
	selected_piece_node.update_drag_position(local_pos)
	var board_pos := tile_nodes.world_pos_to_board_pos(world_pos)
	if tile_nodes.has_tile_node(board_pos):
		tile_nodes.set_drag_hover_tile(board_pos)
	else:
		tile_nodes.clear_drag_hover()
	get_viewport().set_input_as_handled()

func _start_drag() -> void:
	_is_dragging = true
	input_state = InputState.DRAGGING
	_drag_piece_node = selected_piece_node
	selected_piece_node.begin_drag()

func _finish_drag(world_pos: Vector2) -> void:
	var dragged_piece := _drag_piece_node if _drag_piece_node else selected_piece_node
	if not dragged_piece:
		_abort_drag(true)
		return
	
	var target_pos := tile_nodes.world_pos_to_board_pos(world_pos)
	var target_piece_node: PieceNode = null
	if b.piece_map.has_piece(target_pos):
		target_piece_node = piece_nodes.get_piece_node_by_pos(target_pos)
	
	input_state = InputState.NONE
	tile_nodes.clear_drag_hover()
	_is_dragging = false
	_drag_piece_node = null
	
	# The match may have ended while the piece was held
	if b.is_match_over():
		dragged_piece.end_drag(true)
		return
	
	if b.team_to_move != player_team and Settings.premoving_enabled and _can_premove_to(dragged_piece, target_pos):
		dragged_piece.end_drag(true)
		_set_premove(dragged_piece, target_pos)
	elif b.team_to_move == player_team:
		selected_piece_node = dragged_piece
		# A legal move carries on from where the piece was dropped
		dragged_piece.end_drag(false)
		if _can_puppet(target_piece_node):
			dragged_piece.snap_to_position(dragged_piece.calculate_target_position())
			_choose_puppet(target_piece_node)
		elif not _attempt_move_to(target_pos, target_piece_node):
			dragged_piece.snap_to_position(dragged_piece.calculate_target_position())
			tile_nodes.get_tile_node(dragged_piece.piece().pos).animate_flash(0.9, 0.2)
		elif input_state == InputState.CHOOSING_PROMOTION:
			dragged_piece.snap_to_position(tile_nodes.get_tile_node(target_pos).position)
	else:
		dragged_piece.end_drag(true)
		if tile_nodes.has_tile_node(dragged_piece.piece().pos):
			tile_nodes.get_tile_node(dragged_piece.piece().pos).animate_flash(0.9, 0.2)

func _abort_drag(restore_position: bool = true) -> void:
	if _drag_piece_node and is_instance_valid(_drag_piece_node) and _drag_piece_node.is_dragging():
		_drag_piece_node.end_drag(restore_position)
	_drag_piece_node = null
	_is_dragging = false
	if input_state == InputState.DRAGGING:
		input_state = InputState.NONE
	tile_nodes.clear_drag_hover()

func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos

func _get_player_piece_at_world_pos(world_pos: Vector2) -> PieceNode:
	var board_pos := tile_nodes.world_pos_to_board_pos(world_pos)
	if not b.piece_map.has_piece(board_pos):
		return null
	var piece := b.piece_map.get_piece(board_pos)
	if piece.team != player_team:
		return null
	return piece_nodes.get_piece_node_by_pos(board_pos)

func _on_square_tapped(board_pos: Vector2i) -> void:
	_clear_premove()
	var piece_node: PieceNode = null
	if b.piece_map.has_piece(board_pos):
		piece_node = piece_nodes.get_piece_node_by_pos(board_pos)

	if selected_piece_node:
		if b.team_to_move == player_team:
			if _puppet_node and _attempt_puppet_to(board_pos):
				return
			if piece_node != _puppet_node and _can_puppet(piece_node):
				_choose_puppet(piece_node)
				return
			if _puppet_node:
				# Only the puppet's moves are shown, so step back instead of moving the puppeteer
				if not (piece_node and _can_select(piece_node)):
					_select_piece_node(selected_piece_node)
					return
			elif _attempt_move_to(board_pos, piece_node):
				return
		elif Settings.premoving_enabled:
			if piece_node != selected_piece_node and _can_premove_to(selected_piece_node, board_pos):
				_set_premove(selected_piece_node, board_pos)
				return

	_select_piece_node(piece_node if piece_node and _can_select(piece_node) else null)
	# Enemy pawns can't be selected, but tapping one still shows where it promotes
	_light_promotion_tiles(piece_node)
	if selected_piece_node and b.team_to_move == player_team:
		_explain_blocked_piece(selected_piece_node)

## Shows which pieces are to blame when check leaves a piece without any moves
func _explain_blocked_piece(piece_node: PieceNode) -> void:
	var pos := piece_node.piece().pos
	if b.has_available_moves_from(pos):
		return
	if piece_node.piece().is_distracted():
		piece_node.warn()
		return
	var threats := b.get_check_threats(pos)
	if threats.is_empty():
		return
	var king_node := piece_nodes.get_piece_node_by_pos(b.piece_map.get_king(player_team).pos)
	check_glow.pulse(king_node.calculate_target_position())
	# The tapped piece already has its own animation
	if king_node != piece_node:
		king_node.warn()
	_clear_threat_glows()
	for threat: Piece in threats:
		var threat_node := piece_nodes.get_piece_node_by_pos(threat.pos)
		threat_node.warn()
		var glow: CheckGlow = preload("res://frontend/ui/markers/check_glow.tscn").instantiate()
		# Next to the king's glow, which is drawn between the tiles and the pieces
		check_glow.add_sibling(glow)
		glow.pulse(threat_node.calculate_target_position())
		_threat_glows.append(glow)

func _clear_threat_glows() -> void:
	for glow: CheckGlow in _threat_glows:
		glow.queue_free()
	_threat_glows.clear()

func _update_check_glow(delay: float = 0.0) -> void:
	_clear_threat_glows()
	if b.is_team_in_check(b.team_to_move):
		var king_node := piece_nodes.get_piece_node_by_pos(b.piece_map.get_king(b.team_to_move).pos)
		check_glow.light(king_node.calculate_target_position(), delay)
	else:
		check_glow.clear()

func _on_promotion_ui_cancelled() -> void:
	promotion_ui.hide()
	temp_move_action = null
	input_state = InputState.NONE
	# A dragged pawn waits on the promotion square
	selected_piece_node.snap_to_position(selected_piece_node.calculate_target_position())
	_select_piece_node(null)

func _on_promotion_ui_promotion_chosen(promotion_type: Piece.Type) -> void:
	if ai_vs_ai_mode:
		return
		
	assert(temp_move_action)
	assert(input_state == InputState.CHOOSING_PROMOTION)
	assert(selected_piece_node)
	assert(b.team_to_move == player_team)
	Settings.save_knows_promotion()
	_update_inspect_hint()
	temp_move_action.promo_info = promotion_type
	input_state = InputState.NONE
	perform_move_action(temp_move_action)
	promotion_ui.hide()
	temp_move_action = null
	end_player_turn()

## Lights up the squares where this piece promotes, if it can. Null turns them all off.
func _light_promotion_tiles(piece_node: PieceNode) -> void:
	var piece := piece_node.piece() if piece_node else null
	var promotes := piece != null and PieceRules.get_rule(piece.type).can_promote
	for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
		tile_node.set_promotion_lit(promotes and b.tile_map.is_promotion_tile(tile_node.pos(), piece.team))

func _select_piece_node(piece_node: PieceNode) -> void:
	_light_promotion_tiles(piece_node)
	_release_puppet()
	if selected_piece_node:
		selected_piece_node.set_selected(false)
	selected_piece_node = piece_node
	if piece_node:
		if b.team_to_move != player_team and not Settings.premoving_enabled:
			selected_piece_node = null
			tile_nodes.show_moves([])
			return
		var moves: Array[Move] = []
		# Premove targets would look like moves you can make right now
		if b.team_to_move == player_team:
			moves = b.get_available_moves_from(piece_node.piece().pos)
		tile_nodes.show_moves(moves)
		piece_node.set_selected(true)
	else:
		tile_nodes.show_moves([])

func clear_premoves() -> void:
	_clear_premove()
	if b and b.team_to_move != player_team:
		_select_piece_node(null)

func end_player_turn() -> void:
	if is_replaying:
		return
	if b.is_match_over():
		_on_game_over(b.get_match_result())
		return
	ai_thread2.process_board(b)

func end_ai_turn() -> void:
	if b.is_match_over():
		_on_game_over(b.get_match_result())
		return

	if ai_vs_ai_mode:
		# Trigger next AI's move
		if b.team_to_move == Team.PLAYER:
			ai_thread1.process_board(b)
		else:
			ai_thread2.process_board(b)
		return
	
	if b.team_to_move == player_team:
		if _pointer_down or _is_dragging:
			_pending_premove_execute = true
		else:
			_try_execute_premove()

func _on_game_over(game_result: Match.Result) -> void:
	inspect_ui.close()
	game_over.emit(game_result)
	if game_result == Match.Result.WIN:
		# A beaten boss topples later
		Sounds.play(&"win", 1.1 if is_boss_fight else Sounds.GAME_OVER_GAP)
	elif game_result == Match.Result.LOSE:
		Sounds.play(&"loss", Sounds.GAME_OVER_GAP)
	if game_result == Match.Result.WIN or game_result == Match.Result.LOSE:
		# Not always the team to move, since a stalemate can count as a win for either side
		var defeated_team: Team = Team.ENEMY_AI if game_result == Match.Result.WIN else Team.PLAYER
		var defeated_king_node: PieceNode = piece_nodes.get_king_node(defeated_team)

		if is_boss_fight and game_result == Match.Result.WIN:
			_play_boss_checkmate_animation(defeated_king_node)
		else:
			var particles: OneShotParticles = load("res://frontend/vfx/capture_particles.tscn").instantiate()
			particles.position = defeated_king_node.position
			get_tree().root.add_child(particles)

			for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
				var distance := tile_node.pos().distance_to(defeated_king_node.piece().pos)
				tile_node.animate_flash(1.2, 0.4, distance * 0.10)

			GameCamera.get_instance().shake(0.5, 3)
	else:
		GameCamera.get_instance().shake(0.3, 2)

func _play_boss_checkmate_animation(defeated_king_node: PieceNode) -> void:
	var cam := GameCamera.get_instance()
	var original_zoom := cam.zoom
	var original_pos := cam.position
	var king_world_pos := defeated_king_node.global_position

	# Zoom into the king over 0.6s
	var zoom_tw := cam.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	zoom_tw.tween_property(cam, "zoom", original_zoom * 2.5, 0.6)
	zoom_tw.parallel().tween_property(cam, "position", king_world_pos, 0.6)

	# After zoom settles: topple the king then shake, then zoom back out
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func():
		check_glow.clear()
		var topple := defeated_king_node.visual_pivot.create_tween()
		topple.tween_property(defeated_king_node.visual_pivot, "rotation_degrees", 90.0, 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		topple.parallel().tween_property(defeated_king_node.visual_pivot, "modulate:a", 0.0, 0.5) \
			.set_delay(0.2)
	)
	tw.tween_interval(0.5)
	tw.tween_callback(func(): cam.shake(0.6, 6))
	# Zoom back out
	tw.tween_interval(0.3)
	tw.tween_callback(func():
		var zoom_back := cam.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		zoom_back.tween_property(cam, "zoom", original_zoom, 0.5)
		zoom_back.parallel().tween_property(cam, "position", original_pos, 0.5)
	)
	tw.tween_interval(0.6)
	tw.tween_callback(boss_checkmate_complete.emit)


func _on_ai_thread_move_found(move: Move, _evaluation: float = 0.0) -> void:
	# The player conceded while the AI was thinking
	if is_replaying:
		return
	var from := move.from
	var to := move.to
	var from_node := piece_nodes.get_piece_node_by_pos(from)
	if from_node == null:
		return
	var piece_id := from_node.id()
	var captured_piece_id := 0
	if move.is_capture():
		var captured_pos := to
		if move.is_en_passant():
			captured_pos = Vector2i(to.x, from.y)
		var captured_node := piece_nodes.get_piece_node_by_pos(captured_pos)
		if captured_node:
			captured_piece_id = captured_node.id()
	var move_action: MoveAction = MoveAction.new(piece_id, to, move.info, move.promo_info, captured_piece_id)
	perform_move_action(move_action)
	end_ai_turn()

#region puppeteering

func _get_puppet_moves(puppet_node: PieceNode) -> Array[Move]:
	return b.get_available_moves_from(selected_piece_node.piece().pos).filter(
		func(m: Move): return m.is_puppet() and m.from == puppet_node.piece().pos)

func _can_puppet(piece_node: PieceNode) -> bool:
	return piece_node != null and not _get_puppet_moves(piece_node).is_empty()

func _choose_puppet(piece_node: PieceNode) -> void:
	_release_puppet()
	_puppet_node = piece_node
	piece_node.set_selected(true)
	tile_nodes.show_puppet_moves(_get_puppet_moves(piece_node))

func _release_puppet() -> void:
	if is_instance_valid(_puppet_node):
		_puppet_node.set_selected(false)
	_puppet_node = null

func _attempt_puppet_to(target_pos: Vector2i) -> bool:
	for move: Move in _get_puppet_moves(_puppet_node):
		if move.to == target_pos:
			perform_move_action(MoveAction.new(_puppet_node.id(), move.to, move.info))
			end_player_turn()
			return true
	return false

## Shows which piece pulled the strings
func _pulse_puppeteer(team: Team, puppet_from: Vector2i) -> void:
	for dir in Piece.NEIGHBORS:
		var pos := puppet_from + dir
		if not b.piece_map.has_piece(pos):
			continue
		var piece := b.piece_map.get_piece(pos)
		if piece.team == team and PieceRules.get_rule(piece.type).is_puppeteer:
			piece_nodes.get_piece_node_by_pos(pos).warn()
			return

#endregion

#region utils

## The selected piece's moves, without the ones that move an enemy
func _get_own_moves() -> Array[Move]:
	return b.get_available_moves_from(selected_piece_node.piece().pos).filter(func(m: Move): return not m.is_puppet())

func _can_select(piece_node: PieceNode) -> bool:
	return piece_node.piece().team == player_team

func _can_capture(piece_node: PieceNode) -> bool:
	var available_moves := _get_own_moves()
	for move: Move in available_moves:
		if move.is_capture() and move.to == piece_node.piece().pos:
			return true
		assert(move.to != piece_node.piece().pos, "you shouldn't be able to move here without a capture flag")
	return false

func _can_move_to_pos(target_pos: Vector2i) -> bool:
	var available_moves := _get_own_moves()
	for move: Move in available_moves:
		if move.to == target_pos:
			return true
	return false

func _get_available_move_to(target: Vector2i) -> Move:
	var available_moves := _get_own_moves()
	for move: Move in available_moves:
		if move.to == target:
			return move
	return null

func _is_promotion_to(target: Vector2i) -> bool:
	for move: Move in _get_own_moves():
		if move.to == target and move.is_promotion():
			return true
	return false

func _get_castle_move_to(pos: Vector2i) -> Move:
	if not selected_piece_node:
		return null
	for move: Move in _get_own_moves():
		if move.is_castle() and move.to == pos:
			return move
	return null

func _get_premove_targets(from: Vector2i) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	if not b.piece_map.has_piece(from):
		return targets
	var piece := b.piece_map.get_piece(from)
	if piece.team != player_team:
		return targets
	var seen: Dictionary = {}
	for move: Move in piece.get_own_moves(b):
		if not seen.has(move.to):
			targets.append(move.to)
			seen[move.to] = true
	for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
		var target_pos := tile_node.pos()
		if seen.has(target_pos):
			continue
		if _is_premove_capture_target(piece, target_pos):
			targets.append(target_pos)
			seen[target_pos] = true
	return targets

func _is_premove_capture_target(piece: Piece, target_pos: Vector2i) -> bool:
	if not b.tile_map.has_tile(target_pos):
		return false
	if not piece.is_attacking_square(target_pos, b):
		return false
	if not b.piece_map.has_piece(target_pos):
		return true
	var occupant := b.piece_map.get_piece(target_pos)
	if occupant.team.is_hostile_to(piece.team):
		return true
	# Recapture premove: destination currently has a friendly piece (e.g. piece opponent is about to capture)
	return occupant.team == piece.team

func _can_premove_to(from_piece: PieceNode, target_pos: Vector2i) -> bool:
	for target: Vector2i in _get_premove_targets(from_piece.piece().pos):
		if target == target_pos:
			return true
	return false

func _build_premove_action(from_piece: PieceNode, target_pos: Vector2i) -> MoveAction:
	var piece := from_piece.piece()
	var from := piece.pos
	for move: Move in piece.get_own_moves(b):
		if move.to != target_pos:
			continue
		var captured_piece_id := 0
		if move.is_capture():
			var captured_pos := target_pos
			if move.is_en_passant():
				captured_pos = Vector2i(target_pos.x, from.y)
			if b.piece_map.has_piece(captured_pos):
				captured_piece_id = piece_nodes.get_piece_node_by_pos(captured_pos).id()
		return MoveAction.new(from_piece.id(), target_pos, move.info, Piece.Type.UNSET, captured_piece_id)
	if _is_premove_capture_target(piece, target_pos):
		var captured_piece_id := 0
		if b.piece_map.has_piece(target_pos):
			var occupant := b.piece_map.get_piece(target_pos)
			if occupant.team.is_hostile_to(piece.team):
				captured_piece_id = piece_nodes.get_piece_node_by_pos(target_pos).id()
		return MoveAction.new(from_piece.id(), target_pos, Move.CAPTURE, Piece.Type.UNSET, captured_piece_id)
	return null

func _set_premove(from_piece: PieceNode, target_pos: Vector2i) -> void:
	if not Settings.premoving_enabled:
		return
	var action := _build_premove_action(from_piece, target_pos)
	if action == null:
		return
	premove_action = action
	_show_premove_highlight(from_piece.piece().pos, target_pos)
	_select_piece_node(null)

func _show_premove_highlight(from: Vector2i, to: Vector2i) -> void:
	tile_nodes.highlight_premove_squares([from, to])

func _clear_premove() -> void:
	premove_action = null
	tile_nodes.clear_premove_highlight()

func _is_premove_still_valid() -> bool:
	if premove_action == null:
		return false
	if not piece_nodes.has_piece_node(premove_action.piece_id):
		return false
	var piece_node := piece_nodes.get_piece_node(premove_action.piece_id)
	if not b.piece_map.has_piece(piece_node.piece().pos):
		return false
	return b.piece_map.get_piece(piece_node.piece().pos).team == player_team

func _try_execute_premove() -> void:
	if not Settings.premoving_enabled:
		_clear_premove()
		return
	if not _is_premove_still_valid():
		_clear_premove()
		return
	if b.team_to_move != player_team:
		return
	
	var action := premove_action
	_clear_premove()
	
	var piece_node := piece_nodes.get_piece_node(action.piece_id)
	var previously_selected := selected_piece_node
	selected_piece_node = piece_node
	var target_piece_node: PieceNode = null
	if b.piece_map.has_piece(action.to):
		target_piece_node = piece_nodes.get_piece_node_by_pos(action.to)
	if not _attempt_move_to(action.to, target_piece_node):
		selected_piece_node = previously_selected
		GameCamera.get_instance().shake(0.1, 1.0)

func _attempt_move_to(target_pos: Vector2i, target_piece_node: PieceNode = null) -> bool:
	if not selected_piece_node:
		return false
	if b.team_to_move != player_team:
		return false
	
	assert(selected_piece_node.piece().team == player_team)
	
	var castle_move := _get_castle_move_to(target_pos)
	if castle_move != null:
		var castle_action := MoveAction.new(selected_piece_node.id(), castle_move.to, castle_move.info)
		perform_move_action(castle_action)
		end_player_turn()
		return true
	
	var is_promotion := _is_promotion_to(target_pos)
	if target_piece_node and _can_capture(target_piece_node):
		if is_promotion:
			temp_move_action = MoveAction.new(selected_piece_node.id(), target_piece_node.piece().pos, Move.CAPTURE, Piece.Type.UNSET, target_piece_node.id())
			input_state = InputState.CHOOSING_PROMOTION
			promotion_ui.show()
			return true
		var capture_action := MoveAction.new(selected_piece_node.id(), target_piece_node.piece().pos, Move.CAPTURE, Piece.Type.UNSET, target_piece_node.id())
		perform_move_action(capture_action)
		end_player_turn()
		return true
	
	if not _can_move_to_pos(target_pos):
		return false
	
	var target_move := _get_available_move_to(target_pos)
	if is_promotion:
		temp_move_action = MoveAction.new(selected_piece_node.id(), target_pos, 0, Piece.Type.UNSET)
		input_state = InputState.CHOOSING_PROMOTION
		promotion_ui.show()
		return true
	if target_move != null and target_move.is_en_passant():
		var captured_pos := Vector2i(target_pos.x, selected_piece_node.piece().pos.y)
		var captured_node := piece_nodes.get_piece_node_by_pos(captured_pos)
		if captured_node == null:
			return false
		var captured_piece_id := captured_node.id()
		var en_passant_action := MoveAction.new(selected_piece_node.id(), target_pos, target_move.info, Piece.Type.UNSET, captured_piece_id)
		perform_move_action(en_passant_action)
		end_player_turn()
		return true
	
	var move_info: int = target_move.info if target_move else 0
	if move_info & Move.CAPTURE:
		move_info = move_info & ~Move.CAPTURE
	var move_action := MoveAction.new(selected_piece_node.id(), target_pos, move_info)
	perform_move_action(move_action)
	end_player_turn()
	return true

#endregion

func _resolve_captured_piece_node(move_action: MoveAction, moving_piece_node: PieceNode) -> PieceNode:
	if move_action.captured_piece_id != 0 and piece_nodes.has_piece_node(move_action.captured_piece_id):
		return piece_nodes.get_piece_node(move_action.captured_piece_id)
	if not move_action.is_capture():
		return null
	var captured_pos := move_action.to
	if move_action.is_en_passant():
		captured_pos = Vector2i(move_action.to.x, moving_piece_node.piece().pos.y)
	if not b.piece_map.has_piece(captured_pos):
		return null
	return piece_nodes.get_piece_node_by_pos(captured_pos)

func perform_move_action(move_action: MoveAction) -> void:
	assert(move_action)
	assert(state == BoardNodeState.INITIALIZED)
	
	if not piece_nodes.has_piece_node(move_action.piece_id):
		_clear_premove()
		return
	
	var piece_node: PieceNode = piece_nodes.get_piece_node(move_action.piece_id)
	var prev_team_to_move := b.team_to_move
	var from := piece_node.piece().pos
	var captured_piece_node: PieceNode = _resolve_captured_piece_node(move_action, piece_node)

	# A piece can still be dragged while the enemy moves something else
	if _drag_piece_node and _drag_piece_node in [piece_node, captured_piece_node]:
		_abort_drag(false)

	# For castling, capture the rook's node and destination before the board
	# state changes (the rook's original square becomes empty afterwards)
	var castle_rook_node: PieceNode = null
	var castle_rook_to := Vector2i.ZERO
	if move_action.is_castle():
		var king_from := piece_node.piece().pos
		var castle_dir := Vector2i.RIGHT if move_action.to.x > king_from.x else Vector2i.LEFT
		var rook_from := king_from + castle_dir
		while b.tile_map.has_tile(rook_from) and not b.piece_map.has_piece(rook_from):
			rook_from += castle_dir
		assert(b.piece_map.has_piece(rook_from), "Castling rook not found")
		castle_rook_node = piece_nodes.get_piece_node_by_pos(rook_from)
		castle_rook_to = king_from + castle_dir

	var move_info := move_action.info
	if move_action.is_capture() and captured_piece_node == null:
		move_info = move_info & ~Move.CAPTURE
		move_info = move_info & ~Move.EN_PASSANT

	# Update backend board state
	b = b.perform_move(Move.new(piece_node.piece().pos, move_action.to, move_info, move_action.promo_info))
	
	# Handle captures
	if captured_piece_node:
		var shake_intensity := minf(2.0, captured_piece_node.piece().get_worth() * 0.15)
		GameCamera.get_instance().shake(0.2, shake_intensity)
		var capture_particles: Node2D = preload("res://frontend/vfx/capture_particles.tscn").instantiate()
		add_child(capture_particles)
		capture_particles.position = captured_piece_node.position + Vector2(0, 5)
		if piece_nodes.has_piece_node(captured_piece_node.id()):
			piece_nodes.free_piece_node(captured_piece_node.id())
	elif move_action.is_check():
		GameCamera.get_instance().shake(0.2, 2.0)
	
	var slide := piece_node.position.distance_to(tile_nodes.get_tile_node(move_action.to).position)
	Sounds.play_move(slide, captured_piece_node != null, move_action.is_promotion(), b.is_team_in_check(b.team_to_move))

	# Handle promotions
	if move_action.is_promotion():
		# Get the new piece
		var new_piece := b.piece_map.get_piece(move_action.to)
		# Note: this is the position of the sprite, not the coordinates of the piece
		var old_piece_position := piece_node.position
		# Free old piece node
		piece_nodes.free_piece_node(piece_node.id())
		# Spawn new piece node
		piece_node = piece_nodes.spawn_piece(new_piece)
		# put it back in the old position. It will be moved to the new position later
		piece_node.position = old_piece_position

		piece_node.move_to(piece_node.calculate_target_position(), true)
	else:
		# Update piece position in the UI
		piece_node.set_piece(b.piece_map.get_piece(move_action.to))
		piece_node.move_to(piece_node.calculate_target_position())

	# Move the rook for castling. This must happen before the generic update
	# loop below, which would otherwise look up the rook at its now-empty
	# original square.
	if move_action.is_castle():
		assert(castle_rook_node)
		castle_rook_node.set_piece(b.piece_map.get_piece(castle_rook_to))
		castle_rook_node.move_to(castle_rook_node.calculate_target_position())
	
	# Animate target tile color
	var tile_node: TileNode = tile_nodes.get_tile_node(move_action.to)
	tile_node.animate_flash(1.2)
	tile_nodes.highlight_last_move(from, move_action.to)
	_update_check_glow()
	
	# For each other piece node, set piece to be the new piece in the new board
	for p: PieceNode in piece_nodes.get_all_piece_nodes():
		if p != piece_node and !p.is_queued_for_deletion():
			p.set_piece(b.piece_map.get_piece(p.piece().pos))

	# Reset selection state if the move just now was made by the player
	if prev_team_to_move == player_team:
		_select_piece_node(null)
	else:
		# Otherwise, show available moves for the player's next turn
		if selected_piece_node:
			if selected_piece_node.piece() != b.piece_map.get_piece(selected_piece_node.piece().pos):
				# If the selected piece is no longer on the board
				selected_piece_node = null
			else: # Selected piece is still on the board
				tile_nodes.show_moves(b.get_available_moves_from(selected_piece_node.piece().pos))
		_light_promotion_tiles(selected_piece_node)
	if input_state != InputState.CHOOSING_PROMOTION:
		input_state = InputState.NONE
	
	# A premove was planned from where the piece used to be
	var is_premoved_puppet := move_action.info & Move.PUPPET and premove_action and premove_action.piece_id == move_action.piece_id
	if is_premoved_puppet or not _is_premove_still_valid():
		_clear_premove()
	if move_action.info & Move.PUPPET:
		_pulse_puppeteer(prev_team_to_move, from)

	var emitted_info := move_action.info | (Move.CAPTURE if captured_piece_node != null else 0)
	move_performed.emit(prev_team_to_move, Move.new(from, move_action.to, emitted_info, move_action.promo_info), b)

## Goes back to an earlier position on the player's turn
func take_back(board: Board, last_move: Move) -> void:
	_clear_premove()
	_pending_premove_execute = false
	_select_piece_node(null)
	promotion_ui.hide()
	temp_move_action = null
	show_position(board, last_move)
	Sounds.play(&"move", Sounds.LANDING_TIME)
	input_state = InputState.NONE

#region replaying

func init_with_replay(first_board: Board) -> void:
	_reset_board_state()
	b = first_board
	_create_board_ui()
	state = BoardNodeState.INITIALIZED

## Stops the fight, if there is one, and moves the board out from under a panel on the right
func start_replaying(panel_width: float, camera_duration: float = 0.0) -> void:
	cancel_pointer()
	promotion_ui.hide()
	temp_move_action = null
	input_state = InputState.NONE
	_clear_premove()
	_select_piece_node(null)
	is_replaying = true
	is_boss_fight = false
	_panel_width = panel_width
	_fit_camera_to_board(panel_width, camera_duration)

## Works in both directions, and for jumps of any length. The last move is null at the start.
func show_position(board: Board, last_move: Move) -> void:
	cancel_pointer()
	b = board
	tile_nodes.clear_last_move()
	if last_move:
		tile_nodes.highlight_last_move(last_move.from, last_move.to)

	var arriving: Array[Piece] = board.piece_map.get_all_pieces().duplicate()
	var leaving: Array[PieceNode] = []
	for node in piece_nodes.get_all_piece_nodes():
		if node.is_queued_for_deletion():
			continue
		# Bosses fade out when checkmated
		node.visual_pivot.modulate.a = 1.0
		node.reset_visual_pivot()
		var old := node.piece()
		var same := arriving.find_custom(func(p: Piece): return p.pos == old.pos and p.type == old.type and p.team == old.team)
		if same == -1:
			leaving.append(node)
		else:
			node.set_piece(arriving.pop_at(same), true)

	var changing: Array[Piece] = []
	for piece in arriving:
		var mover := leaving.find_custom(func(n: PieceNode): return n.piece().type == piece.type and n.piece().team == piece.team)
		if mover == -1:
			changing.append(piece)
			continue
		var node: PieceNode = leaving.pop_at(mover)
		node.set_piece(piece, true)
		node.move_to(node.calculate_target_position())
	# What's left was captured or promoted, or is coming back from that
	for piece in changing:
		var node := piece_nodes.spawn_piece(piece)
		var old := leaving.find_custom(func(n: PieceNode): return n.piece().team == piece.team)
		if old != -1:
			var old_node: PieceNode = leaving.pop_at(old)
			node.position = old_node.position
			piece_nodes.free_piece_node(old_node.id())
			node.move_to(node.calculate_target_position())
	for node in leaving:
		piece_nodes.free_piece_node(node.id())
	_update_check_glow()
	if last_move and is_replaying:
		Sounds.play_move(INF, last_move.is_capture(), last_move.is_promotion(), board.is_team_in_check(board.team_to_move))

#endregion

func start_ai_vs_ai() -> void:
	ai_vs_ai_mode = true
	ai_thread1.process_board(b)

func stop_ai_vs_ai() -> void:
	ai_vs_ai_mode = false

#region helper functions

func _reset_board_state() -> void:
	if state == BoardNodeState.INITIALIZED:
		state = BoardNodeState.NOT_INITIALIZED
		# Reset UI elements
		for piece_node: PieceNode in piece_nodes.get_all_piece_nodes():
			piece_node.queue_free()
		for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
			tile_node.queue_free()
		# AI thread is stateless, so we don't need to reset it
		promotion_ui.hide()
		input_state = InputState.NONE
		selected_piece_node = null
		temp_move_action = null
		premove_action = null
		_pointer_down = false
		_is_dragging = false
		_drag_piece_node = null
		_press_piece_node = null
		_pending_premove_execute = false
		_cancel_hold()
		inspect_ui.close()
		tile_nodes.clear_premove_highlight()
		tile_nodes.clear_last_move()
		check_glow.clear()

func _create_board_ui() -> void:
	tile_nodes.create_tile_nodes(b.tile_map.get_all_tiles(), is_boss_fight)
	for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
		var pos := tile_node.pos()
		if _get_promoting_team(pos):
			tile_node.show_as_promotion_tile()
	_update_inspect_hint()
	var pieces := b.piece_map.get_all_pieces()
	for piece in pieces:
		# The boss's army arrives in _play_boss_intro instead
		var in_boss_army := is_boss_fight and piece.team == Team.ENEMY_AI
		var piece_node := piece_nodes.spawn_piece(piece, not in_boss_army, is_boss_fight)
		if in_boss_army:
			piece_node.modulate.a = 0.0
		assert(b.piece_map.has_piece(piece_node.piece().pos))
		assert(b.piece_map.get_piece(piece_node.piece().pos) == piece_node.piece())
	assert(piece_nodes.get_all_piece_nodes().size() == pieces.size(), "Did not spawn all pieces")
	if not is_boss_fight:
		_update_check_glow(_spawn_duration())
	_fit_camera_to_board()

func _play_boss_intro() -> void:
	input_state = InputState.INTRO
	var army := piece_nodes.get_all_piece_nodes().filter(
		func(p: PieceNode): return p.piece().team == Team.ENEMY_AI)
	var king := piece_nodes.get_king_node(Team.ENEMY_AI)
	army.erase(king)
	army.sort_custom(func(a: PieceNode, c: PieceNode): return a.piece().pos.x < c.piece().pos.x)

	var tw := create_tween()
	tw.tween_interval(0.9) # The board has rippled in by now
	for piece_node: PieceNode in army:
		tw.tween_callback(_drop_piece.bind(piece_node, 1.0))
		tw.tween_interval(minf(0.16, 1.2 / army.size()))
	tw.tween_interval(0.35)
	tw.tween_callback(_drop_piece.bind(king, 2.0))
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		input_state = InputState.NONE
		_update_check_glow()
		boss_intro_finished.emit()
		if _starts_without_player():
			end_player_turn()
	)

# Moving a piece while it is still spawning in would leave it in the wrong place
func _start_ai_turn_after_spawn() -> void:
	var tw := create_tween()
	tw.tween_interval(_spawn_duration())
	tw.tween_callback(end_player_turn)

func _spawn_duration() -> float:
	var delay := 0.0
	for tile: Vector2i in b.tile_map.get_all_tiles():
		delay = maxf(delay, TileNodes.spawn_delay(tile, false))
	return delay + 0.6

func _drop_piece(piece_node: PieceNode, weight: float) -> void:
	var landing := piece_node.calculate_target_position()
	piece_node.position = landing + Vector2(0, -90) * weight
	piece_node.modulate = Color.WHITE
	piece_node.scale = Vector2(0.8, 1.35) * (0.7 + 0.3 * weight)
	var tw := piece_node.create_tween()
	tw.tween_property(piece_node, "position", landing, 0.12 + 0.08 * weight).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_on_boss_piece_landed.bind(piece_node, weight))
	tw.tween_property(piece_node, "scale", Vector2(1.3, 0.7), 0.06)
	tw.tween_property(piece_node, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_boss_piece_landed(piece_node: PieceNode, weight: float) -> void:
	var dust: Node2D = preload("res://frontend/vfx/dust_particles.tscn").instantiate()
	add_child(dust)
	dust.position = piece_node.position + Vector2(0, 8)
	GameCamera.get_instance().shake(0.12 * weight, 0.7 * weight * weight)
	Sounds.play(&"move", 0.0, 1.0 if weight <= 1.0 else 0.7)
	var landed_on := piece_node.piece().pos
	tile_nodes.get_tile_node(landed_on).animate_flash(1.3)
	if weight > 1.0:
		for tile_node: TileNode in tile_nodes.get_all_tile_nodes():
			tile_node.animate_flash(1.2, 0.4, tile_node.pos().distance_to(landed_on) * 0.06)

func _fit_camera_to_board(panel_width: float = 0.0, duration: float = 0.0) -> void:
	var cam := GameCamera.get_instance()
	if cam == null:
		return
	const TILE_PX := 16.0
	const PADDING_PX := 100.0
	# Boss fights keep both sides clear for the portrait while staying centered
	var side_padding := 320.0 if is_boss_fight else PADDING_PX
	var half := Config.max_board_size * 0.5
	var min_world := Vector2(INF, INF)
	var max_world := Vector2(-INF, -INF)
	for tile in b.tile_map.get_all_tiles():
		var wp := (Vector2(tile) - Vector2(half, half)) * TILE_PX - Vector2.ONE * TILE_PX * 0.5
		min_world = min_world.min(wp)
		max_world = max_world.max(wp + Vector2(TILE_PX, TILE_PX))
	var board_size := max_world - min_world
	var board_center := (min_world + max_world) * 0.5
	var viewport_size := get_viewport_rect().size - Vector2(panel_width, 0)
	var zoom_fit := minf(
		(viewport_size.x - side_padding * 2.0) / board_size.x,
		(viewport_size.y - PADDING_PX * 2.0) / board_size.y
	)
	var zoom := Vector2(zoom_fit, zoom_fit)
	var center := board_center + Vector2(panel_width / 2.0 / zoom_fit, 0)
	if duration > 0.0:
		var tw := cam.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cam, "zoom", zoom, duration)
		tw.tween_property(cam, "position", center, duration)
	else:
		cam.zoom = zoom
		cam.position = center

func _trigger_ai_move() -> void:
	if b.team_to_move == Team.PLAYER:
		ai_thread1.process_board(b)
	else:
		ai_thread2.process_board(b)

#endregion
