class_name ABSearchAIV5 extends AbstractAI

## How much a capture can gain beyond the captured piece's worth, e.g. from
## better piece positions
const CAPTURE_MARGIN := 1.0

## How many board states to search per move
var max_states: int
var max_depth := 20
var careless_chance := 0.0
## Otherwise, draws are scored like any other position
var sees_draws := true
var eval_randomness: float
var strength_estimation_randomness: float

var _states_searched: int
var _deadline_ms: int
var _is_first_pass: bool
## Maps position hashes to the best move found by the previous, shallower search
var _best_moves: Dictionary[int, Move] = {}

func _init(_max_states: int = 1000, _eval_randomness: float = 0, _strength_randomness: float = 0) -> void:
	max_states = _max_states
	eval_randomness = _eval_randomness
	strength_estimation_randomness = _strength_randomness

## Searches one move deeper at a time until the search budget runs out
func get_move(board: Board) -> Move:
	_states_searched = 0
	_deadline_ms = Time.get_ticks_msec() + roundi(Config.ai.max_think_seconds * 1000)
	_best_moves.clear()
	
	var moves := board.get_available_moves()
	if moves.size() == 1:
		return moves[0]
	if randf() < careless_chance:
		return _get_careless_move(moves, board)
	
	var best_move: Move = moves[0]
	for depth in range(1, max_depth + 1):
		_is_first_pass = depth == 1
		var result := _get_best_result(board, depth, -INF, INF, true)
		# A partial result is safe to use, since the previous best move is
		# searched first
		if result:
			best_move = result.move
			last_evaluation = result.evaluation
		if _is_out_of_budget() or is_inf(result.evaluation):
			break
	return best_move

## The best looking move if the opponent never got to reply, so it can lose pieces
func _get_careless_move(moves: Array[Move], board: Board) -> Move:
	var is_player: bool = board.team_to_move == Team.PLAYER
	var best_move: Move = null
	for move in moves:
		var evaluation := evaluate(board.perform_move(move))
		if best_move == null or (evaluation > last_evaluation if is_player else evaluation < last_evaluation):
			best_move = move
			last_evaluation = evaluation
	return best_move

func _is_out_of_budget() -> bool:
	if cancelled:
		return true
	# Always finish the first pass, so that every considered move gets a score
	if _is_first_pass:
		return false
	return _states_searched >= max_states or Time.get_ticks_msec() >= _deadline_ms

## If the budget runs out, returns the best result so far, or null if there is none
func _get_best_result(board: Board, depth: int, alpha: float, beta: float, is_root := false) -> Result:
	_states_searched += 1
	if board.is_match_over():
		return Result.new(evaluate(board), null)
	if depth == 0:
		return Result.new(_search_captures(board, alpha, beta), null)
	
	var moves := board.get_available_moves()
	
	assert(!moves.is_empty(), "No moves found, but is_match_over() is false")
	
	sort_moves_by_strength_desc(moves, board)
	var position_hash := board.hash()
	if _best_moves.has(position_hash):
		_move_to_front(moves, _best_moves[position_hash])
	
	# Never overlook one of the AI's own options
	if not is_root:
		moves = moves.slice(0, Config.ai.max_moves_to_consider)
	
	var is_player: bool = board.team_to_move == Team.PLAYER
	var best_result: Result = null
	for move in moves:
		var result := _get_best_result(board.perform_move(move), depth - 1, alpha, beta)
		if _is_out_of_budget():
			return best_result
		
		var evaluation := result.evaluation
		if !best_result or (evaluation > best_result.evaluation if is_player else evaluation < best_result.evaluation):
			best_result = Result.new(evaluation, move)
		
		if is_player:
			alpha = maxf(alpha, evaluation)
		else:
			beta = minf(beta, evaluation)
		if alpha >= beta:
			break
	
	_best_moves[position_hash] = best_result.move
	return best_result

## Quiescence search: plays out captures so that a position isn't scored in the
## middle of a trade. Either side can stop capturing at any point.
func _search_captures(board: Board, alpha: float, beta: float) -> float:
	var current_evaluation := evaluate(board)
	var best_evaluation := current_evaluation
	if board.is_match_over():
		return best_evaluation
	
	var is_player: bool = board.team_to_move == Team.PLAYER
	if is_player:
		alpha = maxf(alpha, best_evaluation)
	else:
		beta = minf(beta, best_evaluation)
	if alpha >= beta:
		return best_evaluation
	
	var captures := board.get_available_captures()
	_sort_captures(captures, board)
	for move in captures:
		# Checks are never skipped, since they could be checkmate
		if not move.is_promotion() and not move.is_check():
			# Skip captures that are too small to change the result
			var max_gain := _get_captured_worth(move, board) + CAPTURE_MARGIN
			if (current_evaluation + max_gain <= alpha) if is_player else (current_evaluation - max_gain >= beta):
				continue
			if _is_losing_capture(move, board):
				continue
		
		_states_searched += 1
		var evaluation := _search_captures(board.perform_move(move), alpha, beta)
		if _is_out_of_budget():
			break
		
		if is_player:
			best_evaluation = maxf(best_evaluation, evaluation)
			alpha = maxf(alpha, evaluation)
		else:
			best_evaluation = minf(best_evaluation, evaluation)
			beta = minf(beta, evaluation)
		if alpha >= beta:
			break
	return best_evaluation

## Most valuable captured piece first, then least valuable capturing piece
func _sort_captures(captures: Array[Move], board: Board) -> void:
	var scores: Dictionary[Move, float] = {}
	for move in captures:
		scores[move] = _get_captured_worth(move, board) * 100 - board.rules.get_worth(board.piece_map.get_piece(move.from))
	captures.sort_custom(func(a: Move, b: Move) -> bool: return scores[a] > scores[b])

func _get_captured_worth(move: Move, board: Board) -> float:
	var captured_pos := Vector2i(move.to.x, move.from.y) if move.is_en_passant() else move.to
	return board.rules.get_worth(board.piece_map.get_piece(captured_pos))

## Whether the move captures a defended piece with a more valuable one
func _is_losing_capture(move: Move, board: Board) -> bool:
	var piece := board.piece_map.get_piece(move.from)
	# Trading a bishop for a knight is not considered losing
	if board.rules.get_worth(piece) <= _get_captured_worth(move, board) + 0.5:
		return false
	return board.is_square_under_attack(move.to, piece.team.opponent())

func _move_to_front(moves: Array[Move], target: Move) -> void:
	for i in moves.size():
		var move := moves[i]
		if move.from == target.from and move.to == target.to and move.promo_info == target.promo_info:
			moves.remove_at(i)
			moves.push_front(move)
			return

func evaluate(board: Board) -> float:
	if board.is_match_over():
		match board.get_match_result():
			Match.Result.WIN:
				return INF
			Match.Result.LOSE:
				return -INF
			_ when sees_draws:
				return 0
	
	var eval := 0.0
	for piece in board.piece_map.get_all_pieces():
		if piece.team == Team.PLAYER:
			eval += calculate_piece_worth(piece, board)
		else:
			eval -= calculate_piece_worth(piece, board)
	
	eval += calculate_king_mobility_penalty(board, Team.ENEMY_AI)
	eval -= calculate_king_mobility_penalty(board, Team.PLAYER)
	
	# Penalize long sequences of moves that achieve the same outcome as a short sequence
	eval *= 100.0 / float(board.turn_number + 100)

	return eval + randf_range(-eval_randomness, eval_randomness)

func sort_moves_by_strength_desc(moves: Array[Move], board: Board) -> void:
	if moves.size() == 1:
		return
	var move_strength_cache := {}
	moves.sort_custom(func(m1: Move, m2: Move) -> bool:
		if not move_strength_cache.has(m1):
			move_strength_cache[m1] = estimate_move_strength(m1, board)
		if not move_strength_cache.has(m2):
			move_strength_cache[m2] = estimate_move_strength(m2, board)
		return move_strength_cache[m1] > move_strength_cache[m2]
	)

func estimate_move_strength(move: Move, board: Board) -> float:
	if move.is_puppet():
		return _estimate_puppet_strength(move, board)
	var strength := 0.0
	
	var piece := board.piece_map.get_piece(move.from)
	var opposing_team := piece.team.opponent()
	var enemy_pieces := board.piece_map.get_team_pieces(opposing_team)
	var only_king_left := enemy_pieces.size() == 1
	
	# Capture estimation
	if move.is_capture():
		# En passant captures the pawn beside the (empty) landing square.
		var captured_pos := move.to
		if move.is_en_passant():
			captured_pos = Vector2i(move.to.x, move.from.y)
		var captured_piece := board.piece_map.get_piece(captured_pos)
		strength += 2.0 + 2.0 * calculate_piece_worth(captured_piece, board)
		
		# Check if this is a recapture
		if board.previous_boards.size() >= 2:
			var prev_board := board.previous_boards[1]
			if prev_board.piece_map.has_piece(move.to):
				var prev_piece := prev_board.piece_map.get_piece(move.to)
				if prev_piece.team == piece.team:
					# This is a recapture - the piece we're capturing just captured one of our pieces
					strength += 5.5
	
	# Promotion estimation
	if move.is_promotion() and move.promo_info == Piece.Type.QUEEN:
		strength += 20.0
	
	if move.is_check():
		strength += 4.0

	# Defensive move estimation
	strength += _evaluate_defensive_move(move, piece, board, opposing_team)

	# Pawn movement estimation
	if enemy_pieces.size() < 4 and (piece.type == Piece.Type.PAWN or piece.type == Piece.Type.BEROLINA):
		if absi(move.to.y - move.from.y) == 2:
			strength += 3.0
		else:
			strength += 2.0

	# King endgame estimation
	if piece.type == Piece.Type.KING and only_king_left:
		var enemy_king: Piece = enemy_pieces[0]
		var old_distance := piece.pos.distance_to(enemy_king.pos)
		var new_distance := move.to.distance_to(enemy_king.pos)
		strength += maxf(old_distance - new_distance, 0.0) * 1
	
	return strength + randf_range(-strength_estimation_randomness, strength_estimation_randomness)

## The puppet is stuck for a turn, so it can be captured where it lands, and what it guarded is weaker
func _estimate_puppet_strength(move: Move, board: Board) -> float:
	var team := board.team_to_move
	var puppet := board.piece_map.get_piece(move.from)
	var strength := 1.0
	if move.is_check():
		strength += 4.0
	var attackers := board.get_pieces_attacking_square(move.to, team)
	if not attackers.is_empty():
		var is_defended := board.get_pieces_attacking_square(move.to, puppet.team).any(
			func(p: Piece): return p != puppet)
		var cost: float = attackers.map(func(p: Piece): return board.rules.get_worth(p)).min() if is_defended else 0.0
		strength += maxf(board.rules.get_worth(puppet) - cost, 0.0) * 1.5
	for piece in board.piece_map.get_team_pieces(puppet.team):
		# It no longer defends a piece that can be captured
		if piece.type != Piece.Type.KING and puppet.is_attacking_square(piece.pos, board) \
		and board.is_square_under_attack(piece.pos, team):
			strength += board.rules.get_worth(piece) * 0.5
	for piece in board.piece_map.get_team_pieces(team):
		if puppet.is_attacking_square(piece.pos, board):
			strength += board.rules.get_worth(piece) * 0.3 if piece.type != Piece.Type.KING else 2.0
	return strength + randf_range(-strength_estimation_randomness, strength_estimation_randomness)

func _rows_to_promotion(piece: Piece, tile_map: BoardTileMap) -> int:
	var steps := tile_map.runway(piece.pos, piece.team)
	var end := piece.pos + piece._get_pawn_facing_direction() * steps
	if tile_map.is_promotion_tile(end, piece.team):
		return steps
	return tile_map.rows_to_far_edge(piece.pos, piece.team)

func calculate_piece_worth(piece: Piece, board: Board) -> float:
	var base_worth := board.rules.get_worth(piece)
	var worth := base_worth

	var opposing_team := piece.team.opponent()
	var enemy_pieces := board.piece_map.get_team_pieces(opposing_team)
	var only_king_left := enemy_pieces.size() == 1
	var is_early_game := board.piece_map.size() >= 20

	if piece.type == Piece.Type.PAWN:
		var is_blocked := false
		var distance_from_end := 0
		var forward_dir: Vector2i = piece._get_pawn_facing_direction()
		var forward_pos: Vector2i = piece.pos + forward_dir
		while board.tile_map.has_tile(forward_pos):
			if board.piece_map.has_piece(forward_pos):
				is_blocked = true
				break
			forward_pos += forward_dir
			distance_from_end += 1
		if not is_blocked:
			distance_from_end = _rows_to_promotion(piece, board.tile_map)
		var position_multiplier := 0.16 if is_blocked else 2.4
		var end_game_multiplier := 0.4 if is_early_game else 2.0 if only_king_left else 0.8
		var blocked_multiplier := 0.2 if is_blocked else 1.0
		var position_bonus := _get_closeness(distance_from_end) * position_multiplier * end_game_multiplier * blocked_multiplier
		worth += position_bonus
	elif piece.type == Piece.Type.BEROLINA:
		# Berolinas move diagonally, so a piece directly in front doesn't block
		# them; just reward advancing towards the promotion edge
		var distance_from_end := _rows_to_promotion(piece, board.tile_map)
		var end_game_multiplier := 0.4 if is_early_game else 2.0 if only_king_left else 0.8
		worth += _get_closeness(distance_from_end) * 2.4 * end_game_multiplier
	elif piece.type == Piece.Type.KNIGHT: # Incentivize knights and bishops to have more places to move
		var available_moves := piece.get_available_moves(board)
		# Note that this includes illegal moves, which is intended -- we just want there to be lots of possible squares for the piece to go to
		worth += available_moves.size() * 0.1 - 0.2
	elif piece.type == Piece.Type.BISHOP:
		var available_moves := piece.get_available_moves(board)
		worth += available_moves.size() * 0.08 - 0.3
	elif piece.type == Piece.Type.JESTER:
		# The payoff of walking up to a valuable piece is often too far ahead to be found by searching
		var best_target := 0.0
		for enemy in enemy_pieces:
			if enemy.type != Piece.Type.KING:
				best_target = maxf(best_target, board.rules.get_worth(enemy) * _get_closeness(piece.pos.distance_to(enemy.pos)))
		worth += best_target * 0.08
	
	if only_king_left:
		assert(enemy_pieces[0].type == Piece.Type.KING)
		var enemy_king: Piece = enemy_pieces[0]
		var distance := piece.pos.distance_to(enemy_king.pos)
		var proximity_bonus: float
		if piece.type == Piece.Type.KING:
			proximity_bonus = _get_closeness(distance) * 0.64
		else:
			proximity_bonus = _get_closeness(distance) * 0.08
		worth += proximity_bonus
	
	var piece_existence_bonus := 0.05
	worth += piece_existence_bonus
	
	return worth

## 1 when the distance is zero, down to 0 at a full board length away
func _get_closeness(distance: float) -> float:
	return maxf(0, 1 - distance / Config.max_board_size)

func calculate_king_mobility_penalty(board: Board, team: Team) -> float:
	var team_pieces := board.piece_map.get_team_pieces(team)
	if team_pieces.size() == 1 and team_pieces[0].type == Piece.Type.KING:
		var king := team_pieces[0]
		var moveable_squares := 0
		
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				
				var check_pos := king.pos + Vector2i(dx, dy)
				if board.tile_map.has_tile(check_pos) and \
				not board.piece_map.has_piece(check_pos):
					moveable_squares += 1
		
		return (8.0 - moveable_squares) * 0.08
	return 0.0

func _evaluate_defensive_move(move: Move, piece: Piece, board: Board, opposing_team: Team) -> float:
	# Evaluates the defensive value of a move based on piece safety
	var strength := 0.0
	var piece_worth := board.rules.get_worth(piece)
	
	var current_pos_attacker_worth: float = 0
	var current_pos_threatened := false
	var new_pos_attacker_worth: float = 0
	var new_pos_threatened := false
	
	if !board.is_square_under_attack(piece.pos, opposing_team):
		return 0.0
	# Check if current position is threatened by a less valuable piece
	var attackers := board.get_pieces_attacking_square(piece.pos, opposing_team)
	for attacker in attackers:
		current_pos_attacker_worth = minf(current_pos_attacker_worth, board.rules.get_worth(attacker))
	
	# Check if new position is threatened by a less valuable piece
	var new_pos_attackers := board.get_pieces_attacking_square(move.to, opposing_team)
	for attacker in new_pos_attackers:
		new_pos_attacker_worth = minf(new_pos_attacker_worth, board.rules.get_worth(attacker))

	current_pos_threatened = current_pos_attacker_worth < board.rules.get_worth(piece)
	new_pos_threatened = new_pos_attacker_worth < board.rules.get_worth(piece)

	if current_pos_threatened and !new_pos_threatened:
		# Moving from a threatened square to a safe square - this is defensive
		# Higher value pieces get higher defensive priority
		strength += (piece_worth - current_pos_attacker_worth) * 1.0
	elif current_pos_threatened and new_pos_threatened:
		# Moving from one threatened square to another - still defensive but less ideal
		strength += (piece_worth - new_pos_attacker_worth) * 0.2
	elif !current_pos_threatened and new_pos_threatened:
		# Moving from a safe square to a threatened square - this is bad
		strength -= (piece_worth - new_pos_attacker_worth) * 0.8
	
	return strength

class Result extends RefCounted:
	var evaluation: float
	var move: Move
	
	func _init(_evaluation: float, _move: Move) -> void:
		evaluation = _evaluation
		move = _move
	
	func _to_string() -> String:
		return "%s, Eval %.3f" % [str(move), evaluation]
