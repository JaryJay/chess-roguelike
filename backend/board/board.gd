class_name Board

const HASH_PRIME := 1099511628211

var tile_map: BoardTileMap
var piece_map: BoardPieceMap
var team_to_move: Team
var previous_boards: Array[Board] = []
## Shared by every board of a fight
var rules: RuleSet

# The following fields are not included in the hash
var turn_number: int = 1
## Dictionary from int to int. Maps position hashes to the repetition count
var position_counts: Dictionary = {}
var _match_result: Match.Result = Match.Result.UNCOMPUTED

func _init(_tile_map: BoardTileMap = null, _piece_map: BoardPieceMap = null, _rules: RuleSet = null) -> void:
	tile_map = _tile_map if _tile_map else BoardTileMap.new()
	piece_map = _piece_map if _piece_map else BoardPieceMap.new()
	rules = _rules if _rules else RuleSet.standard()
	team_to_move = Team.PLAYER

func get_available_moves() -> Array[Move]:
	var all_moves: Array[Move] = []
	for piece: Piece in piece_map.get_all_pieces():
		if piece.team != team_to_move: continue
		all_moves.append_array(get_available_moves_from(piece.pos))
	return all_moves

func get_available_captures() -> Array[Move]:
	var captures: Array[Move] = []
	for piece in piece_map.get_team_pieces(team_to_move):
		for move in piece.get_available_moves(self):
			if move.is_capture():
				captures.append(move)
	return _filter_out_illegal_moves_and_tag_check_moves(captures)

func has_available_moves_from(from: Vector2i) -> bool:
	assert(piece_map.has_piece(from), "Must be a piece there")
	var piece := piece_map.get_piece(from)
	var moves := piece.get_available_moves(self)
	for move: Move in moves:
		var filtered_moves := _filter_out_illegal_moves_and_tag_check_moves([move])
		if !filtered_moves.is_empty():
			return true
	return false

func get_available_moves_from(from: Vector2i) -> Array[Move]:
	assert(piece_map.has_piece(from), "Must be a piece there")
	var piece := piece_map.get_piece(from)
	var moves := piece.get_available_moves(self)
	moves = _filter_out_illegal_moves_and_tag_check_moves(moves)
	return moves

func _filter_out_illegal_moves_and_tag_check_moves(moves: Array[Move]) -> Array[Move]:
	for i in range(moves.size() - 1, -1, -1):
		var move := moves[i]
		var next_board := _board_with_move_applied(move)
		if next_board.is_team_in_check(team_to_move):
			moves.remove_at(i)
		elif next_board.is_team_in_check(next_board.team_to_move):
			move.info = move.info | Move.CHECK
	return moves

func perform_move(move: Move) -> Board:
	var current_team_to_move := team_to_move
	
	assert(piece_map.has_piece(move.from), "No piece at the move's start")
	var piece_to_move := piece_map.get_piece(move.from)
	assert((piece_to_move.team == current_team_to_move) != move.is_puppet(), "Only puppet moves can move someone else's piece")
	if move.is_en_passant():
		# The captured pawn sits beside the destination, not on it.
		var ep_captured_pos := Vector2i(move.to.x, move.from.y)
		assert(!piece_map.has_piece(move.to), "En passant lands on an empty square")
		assert(piece_map.has_piece(ep_captured_pos), "There must be a pawn to capture en passant")
	elif move.is_capture():
		assert(piece_map.has_piece(move.to), "There must be a piece being captured")
	elif not move.is_castle():
		assert(!piece_map.has_piece(move.to), "There must not be a piece at the destination if it's neither a capture nor a castle")
	
	var next_board := _board_with_move_applied(move)
	
	# Store this board in the next board's history
	next_board.previous_boards = previous_boards.duplicate()
	next_board.previous_boards.push_front(self)
	if next_board.previous_boards.size() > 5:
		next_board.previous_boards.pop_back()
	
	# If the move is a capture, promotion, or pawn-like move, then the board
	# is changed "permanently" so we don't have to store all the previous
	# board positions. Pawns that can go back don't change it permanently.
	var is_one_way: bool = PieceRules.get_rule(piece_to_move.type).can_promote and not rules.can_pawns_go_back(piece_to_move.team)
	if !move.is_capture() and !move.is_promotion() and !is_one_way:
		next_board.position_counts = position_counts.duplicate()
	var pos_hash := next_board.hash()
	next_board.position_counts[pos_hash] = next_board.position_counts.get(pos_hash, 0) + 1

	assert(!next_board.is_team_in_check(current_team_to_move), "A move cannot put your own team in check")
	
	return next_board

## Like perform_move, but leaves out previous_boards and position_counts
func _board_with_move_applied(move: Move) -> Board:
	var piece_to_move := piece_map.get_piece(move.from)
	var next_board := Board.new(tile_map, piece_map.duplicate(), rules)
	next_board.team_to_move = team_to_move.opponent()
	next_board.turn_number = turn_number + 1
	for piece in piece_map.get_team_pieces(team_to_move):
		if piece.is_distracted():
			# Boards share their pieces, so this one must not be changed
			var recovered := piece.duplicate()
			recovered.info &= ~Piece.DISTRACTED
			next_board.piece_map.remove_piece(piece.pos)
			next_board.piece_map.put_piece(piece.pos, recovered)
	
	if move.is_castle():
		_apply_castle_move(next_board, move, piece_to_move)
		return next_board
	
	if move.is_capture():
		# The pawn captured by en passant sits beside the destination, not on it
		var captured_pos := Vector2i(move.to.x, move.from.y) if move.is_en_passant() else move.to
		assert(piece_map.get_piece(captured_pos).team.is_hostile_to(team_to_move), "Cannot capture friendly pieces")
		next_board.piece_map.remove_piece(captured_pos)
	
	next_board.piece_map.remove_piece(move.from)
	var new_piece: Piece
	if move.is_promotion():
		new_piece = Piece.new(move.get_promotion_type(), team_to_move, move.to, 0)
	else:
		new_piece = piece_to_move.duplicate()
		# Track movement so castling rights can be revoked once a king or
		# rook has moved, and first-move bonuses (pawn/berolina double
		# steps) are only available once
		if PieceRules.get_rule(piece_to_move.type).tracks_moved:
			new_piece.info = new_piece.info | Piece.MOVED
		if move.is_puppet():
			new_piece.info |= Piece.DISTRACTED
	next_board.piece_map.put_piece(move.to, new_piece)
	return next_board

## Moves both the king and its rook for a castling move
func _apply_castle_move(next_board: Board, move: Move, king: Piece) -> void:
	var castle_dir := Vector2i.RIGHT if move.to.x > move.from.x else Vector2i.LEFT

	# Locate the rook the king is castling with
	var rook_pos := move.from + castle_dir
	while tile_map.has_tile(rook_pos) and not piece_map.has_piece(rook_pos):
		rook_pos += castle_dir
	assert(piece_map.has_piece(rook_pos), "Castling rook not found")
	var rook := piece_map.get_piece(rook_pos)
	assert(
		rook.type == Piece.Type.ROOK and rook.team == king.team,
		"Castling target must be a friendly rook"
	)

	next_board.piece_map.remove_piece(move.from)
	next_board.piece_map.remove_piece(rook_pos)

	var new_king := king.duplicate()
	new_king.info = new_king.info | Piece.MOVED
	next_board.piece_map.put_piece(move.to, new_king)

	# The rook lands on the square the king moved across
	var new_rook := rook.duplicate()
	new_rook.info = new_rook.info | Piece.MOVED
	next_board.piece_map.put_piece(move.from + castle_dir, new_rook)

## Whether the king on that team is in check
## In a valid board state, is_team_in_check(team_to_move) should always be false
func is_team_in_check(team: Team) -> bool:
	var team_king := piece_map.get_king(team)
	
	for piece in piece_map.get_team_pieces(team.opponent()):
		if piece.is_attacking_square(team_king.pos, self):
			return true
	return false

## The enemy pieces that stop a piece from moving, by giving check now or after one of its moves
func get_check_threats(from: Vector2i) -> Array[Piece]:
	var enemy := team_to_move.opponent()
	var threats := get_pieces_attacking_square(piece_map.get_king(team_to_move).pos, enemy)
	for move: Move in piece_map.get_piece(from).get_available_moves(self):
		var next_board := _board_with_move_applied(move)
		var king_pos := next_board.piece_map.get_king(team_to_move).pos
		for piece: Piece in next_board.get_pieces_attacking_square(king_pos, enemy):
			if not threats.has(piece):
				threats.append(piece)
	return threats

func is_match_over() -> bool:
	return get_match_result() != Match.Result.IN_PROGRESS

func get_match_result() -> Match.Result:
	if _match_result == Match.Result.UNCOMPUTED:
		_match_result = _compute_match_result()
		assert(_match_result != Match.Result.UNCOMPUTED, "Match result was not computed")
	return _match_result

#region: match result computation

func _compute_match_result() -> Match.Result:
	assert(_match_result == Match.Result.UNCOMPUTED, "Match result was already computed")
	
	# Check for threefold repetition
	if position_counts.get(self.hash(), 0) >= 3:
		return Match.Result.DRAW_THREEFOLD_REPETITION
	
	# Check for insufficient material
	if _is_insufficient_material():
		return Match.Result.DRAW_INSUFFICIENT_MATERIAL
	
	# Check for any legal moves
	var pieces := piece_map.get_all_pieces()
	var has_legal_moves := false
	for piece: Piece in pieces:
		if piece.team != team_to_move:
			continue
		if has_available_moves_from(piece.pos):
			has_legal_moves = true
			break
	
	# If no legal moves, determine if it's checkmate or stalemate
	if !has_legal_moves:
		if is_team_in_check(team_to_move):
			if team_to_move == Team.PLAYER:
				return Match.Result.LOSE
			else:
				return Match.Result.WIN
		else:
			return Match.Result.WIN if rules.has(RuleSet.Relics.LAUREL_WREATH) else Match.Result.DRAW_STALEMATE
	
	return Match.Result.IN_PROGRESS

func _is_insufficient_material() -> bool:
	var pieces := piece_map.get_all_pieces()
	# Filter out kings first since we know there are exactly two
	var non_king_pieces := pieces.filter(func(p): return p.type != Piece.Type.KING)
	
	# King vs King
	if non_king_pieces.is_empty():
		return true
	
	# Jesters can't capture, so they never give check
	if non_king_pieces.all(func(p): return p.type == Piece.Type.JESTER):
		return true
	
	# If there are more than 2 non-king pieces, there must be sufficient material
	if non_king_pieces.size() > 2:
		return false
	
	# A bishop that can also step sideways is enough to force checkmate
	if non_king_pieces.any(func(p: Piece): return p.type == Piece.Type.BISHOP and rules.has_strong_bishops(p.team)):
		return false
	
	# King + Bishop vs King or King + Knight vs King
	if non_king_pieces.size() == 1:
		var piece_type = non_king_pieces[0].type
		return piece_type == Piece.Type.BISHOP or piece_type == Piece.Type.KNIGHT
	
	# Split remaining pieces by team
	var white_pieces := non_king_pieces.filter(func(p): return p.team == Team.PLAYER)
	var black_pieces := non_king_pieces.filter(func(p): return p.team == Team.ENEMY_AI)
	
	# King + Bishop vs King + Bishop (same colored squares)
	if non_king_pieces.size() == 2:
		if white_pieces.size() == 1 and black_pieces.size() == 1:
			var white_piece = white_pieces[0]
			var black_piece = black_pieces[0]
			if white_piece.type == Piece.Type.BISHOP and black_piece.type == Piece.Type.BISHOP:
				# Check if bishops are on same colored squares
				# In chess, squares are same color if (x + y) % 2 is the same
				var white_square_color = (white_piece.pos.x + white_piece.pos.y) % 2
				var black_square_color = (black_piece.pos.x + black_piece.pos.y) % 2
				return white_square_color == black_square_color
	
	return false

#endregion

#region: helper methods
## Whether the square is under attack by the attacking team
func is_square_under_attack(pos: Vector2i, attacking_team: Team) -> bool:
	var pieces := piece_map.get_team_pieces(attacking_team)
	for piece in pieces:
		if piece.is_attacking_square(pos, self):
			return true
	
	return false

func get_pieces_attacking_square(pos: Vector2i, attacking_team: Team) -> Array[Piece]:
	var pieces := piece_map.get_team_pieces(attacking_team)
	var attacking_pieces: Array[Piece] = []
	for piece in pieces:
		if piece.is_attacking_square(pos, self):
			attacking_pieces.append(piece)
	return attacking_pieces
#endregion

#region: object methods

func duplicate() -> Board:
	# In the future, tile_map can change. For now, it's safe to pass the same
	# instance
	var new_board := Board.new(tile_map, piece_map.duplicate(), rules)
	new_board.team_to_move = team_to_move
	new_board.turn_number = turn_number
	new_board.position_counts = position_counts.duplicate()
	new_board._match_result = _match_result
	new_board.previous_boards = previous_boards.duplicate()
	return new_board

func hash() -> int:
	var h := team_to_move.hash()
	for piece in piece_map.get_all_pieces():
		var piece_bits := piece.pos.x | piece.pos.y << 4 | piece.info << 8 | piece.team.hash() << 12 | piece.type << 20
		h = (h ^ piece_bits) * HASH_PRIME
		h ^= h >> 32
	return h

#endregion
