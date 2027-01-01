class_name PiecesGenerator

## Arrangements to choose from when holes box some pieces in, or put a pawn next to its promotion square
const ARRANGEMENTS_TO_TRY := 40
## The most home squares an arrangement can leave empty behind the pawns
const MAX_GAPS := 4

## Only the types that can be generated
## Note that the king is not included here
const PIECE_TYPES := [
	Piece.Type.QUEEN,
	Piece.Type.ROOK,
	Piece.Type.BISHOP,
	Piece.Type.KNIGHT,
	Piece.Type.PAWN,
	Piece.Type.BEROLINA,
	Piece.Type.BERSERKER,
	Piece.Type.JESTER,
]

## `tiles` must be sorted from the top row to the bottom one
static func arrange_piece_positions(board: Board, pieces: Array[Piece], team: Team, tiles: Array[Vector2i]) -> void:
	var army_size := pieces.size()
	assert(tiles.size() / 2 >= army_size, "Half of the board does not have enough tiles")
	
	# Determine back row(s) for the team
	var king: Piece = null
	for p in pieces:
		if p.type == Piece.Type.KING:
			king = p
			break
	assert(king != null, "Army must contain a king")
	
	var king_row_y: int
	var king_row_tiles: Array[Vector2i] = []
	
	if team.is_enemy():
		# Enemy: use the first row(s)
		king_row_y = tiles[0].y
		for t in tiles:
			if t.y == king_row_y:
				king_row_tiles.append(t)
	else:
		# Player: use the last row(s)
		king_row_y = tiles[-1].y
		for t in tiles:
			if t.y == king_row_y:
				king_row_tiles.append(t)
	
	assert(king_row_tiles.size() > 0, "No tiles found for king's back row")
	
	# Arrange the rest in this team's half, closest to home first.
	# The king's tile must be removed after halving: each army removes a different
	# one, so otherwise both halves would include the middle tile of an odd-sized board.
	var home_first := tiles.duplicate()
	if team.is_player():
		home_first.reverse()
	var home_half := home_first.slice(0, tiles.size() / 2)
	
	var best_positions: Array = []
	var fewest_problems := INF
	for i in ARRANGEMENTS_TO_TRY:
		king.pos = king_row_tiles.pick_random()
		var own_half := home_half.duplicate()
		own_half.erase(king.pos)
		# Starts with a tight formation, and loosens up if that doesn't work
		_place_pieces(board, pieces, king, own_half, team, MAX_GAPS * i / (ARRANGEMENTS_TO_TRY - 1))
		var problems := pieces.filter(func(p: Piece): return is_boxed_in(p, board) or can_promote_first_move(p, board)).size()
		if problems < fewest_problems:
			fewest_problems = problems
			best_positions = pieces.map(func(p: Piece): return p.pos)
		if problems == 0:
			break
	for i in army_size:
		pieces[i].pos = best_positions[i]

## Whether the piece couldn't move even if every other piece was out of the way
static func is_boxed_in(piece: Piece, board: Board) -> bool:
	var empty_board := Board.new(board.tile_map, BoardPieceMap.new())
	return piece.get_available_moves(empty_board).is_empty()

## Whether the piece's first move could promote it, if nothing blocked it and there was something to capture
static func can_promote_first_move(piece: Piece, board: Board) -> bool:
	if not PieceRules.get_rule(piece.type).can_promote:
		return false
	var empty_board := Board.new(board.tile_map, BoardPieceMap.new(), board.rules)
	if piece.get_available_moves(empty_board).any(func(m: Move): return m.is_promotion()):
		return true
	var row := piece.pos.y + board.tile_map.forward_y(piece.team)
	return range(piece.pos.x - 1, piece.pos.x + 2).any(func(x: int):
		var target := Vector2i(x, row)
		return board.tile_map.has_tile(target) and board.tile_map.is_promotion_tile(target, piece.team) and piece.is_attacking_square(target, empty_board))

## Pawns want half of the board's rows ahead of them
static func min_pawn_runway(board: Board) -> int:
	var tiles := board.tile_map.get_all_tiles()
	return (tiles[-1].y - tiles[0].y + 1) / 2

## Pieces fill the squares closest to home, except for up to `gaps` of them, and pawns line up in front.
## Pawns prefer squares with enough room ahead that also shield a piece, then any
## with enough room, then whichever have the most room.
static func _place_pieces(board: Board, pieces: Array[Piece], king: Piece, own_half: Array[Vector2i], team: Team, gaps: int) -> void:
	var pawns := pieces.filter(func(p: Piece): return PieceRules.get_rule(p.type).can_promote)
	var others := pieces.filter(func(p: Piece): return p != king and not PieceRules.get_rule(p.type).can_promote)
	
	var num_home_tiles := mini(others.size() + gaps, own_half.size() - pawns.size())
	var piece_tiles := own_half.slice(0, num_home_tiles)
	piece_tiles.shuffle()
	piece_tiles.resize(others.size())
	for i: int in others.size():
		others[i].pos = piece_tiles[i]
	
	var backward := Vector2i(0, -board.tile_map.forward_y(team))
	var shielding: Array[Vector2i] = []
	var roomy: Array[Vector2i] = []
	var cramped: Array[Vector2i] = []
	var min_runway := min_pawn_runway(board)
	for tile: Vector2i in own_half.slice(num_home_tiles):
		if board.tile_map.runway(tile, team) < min_runway:
			cramped.append(tile)
		elif tile + backward == king.pos or piece_tiles.has(tile + backward):
			shielding.append(tile)
		else:
			roomy.append(tile)
	cramped.sort_custom(func(a: Vector2i, b: Vector2i):
		return board.tile_map.runway(a, team) > board.tile_map.runway(b, team))
	
	# With gaps, pawns also spread out to open lines for the pieces behind them
	var pawn_tiles := shielding + roomy
	if gaps > 0:
		pawn_tiles = pawn_tiles.slice(0, pawns.size() + gaps)
		pawn_tiles.shuffle()
	pawn_tiles += cramped
	for i: int in pawns.size():
		pawns[i].pos = pawn_tiles[i]

## Random piece types worth up to `credits`, without the king
static func generate_piece_types(credits: int) -> Array[Piece.Type]:
	var types: Array[Piece.Type] = []
	while true:
		var piece_type := generate_piece_type(credits)
		if piece_type == Piece.Type.UNSET: break
		credits -= PieceRules.get_rule(piece_type).credit_cost
		types.append(piece_type)
	return types

static func generate_army(piece_types: Array[Piece.Type], b: Board, team: Team, tiles: Array[Vector2i]) -> Array[Piece]:
	var army: Array[Piece] = []
	
	# Placeholder position
	army.append(Piece.new(Piece.Type.KING, team, Vector2i(0, 0)))
	for piece_type in piece_types:
		army.append(Piece.new(piece_type, team, Vector2i(0, 0)))
	
	arrange_piece_positions(b, army, team, tiles)
	
	return army

static func generate_piece_type(credits: int) -> Piece.Type:
	if credits < PieceRules.get_rule(Piece.Type.PAWN).credit_cost: return Piece.Type.UNSET
	
	var affordable_types: Array[Piece.Type] = []
	var weights: Array[float] = []
	for type: Piece.Type in PIECE_TYPES:
		assert(PieceRules.get_rule(type) != null)
		assert(PieceRules.get_rule(type).credit_cost > 0)
		if PieceRules.get_rule(type).credit_cost <= credits:
			affordable_types.append(type)
			weights.append(PieceRules.get_rule(type).frequency)
	
	assert(affordable_types.size() >= 1)
	
	return affordable_types[WeightedRandom.pick_index(weights)]

static func sort_tiles_by_y(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y

## Retries when a king would start in check, or when the enemy could checkmate before the player moves
static func populate_board(board: Board, player_types: Array[Piece.Type], enemy_types: Array[Piece.Type], retries: int = 100) -> Board:
	for retry in retries:
		var new_board := board.duplicate()
		new_board.piece_map = BoardPieceMap.new()
		
		# Shuffled so that pieces don't bunch up on one side of a partly filled row.
		# Both armies share the order, which keeps their halves from overlapping.
		var tiles := board.tile_map.get_all_tiles()
		tiles.shuffle()
		tiles.sort_custom(sort_tiles_by_y)
		
		for piece in generate_army(player_types, new_board, Team.PLAYER, tiles) + generate_army(enemy_types, new_board, Team.ENEMY_AI, tiles):
			assert(not new_board.piece_map.has_piece(piece.pos))
			assert(new_board.tile_map.has_tile(piece.pos))
			new_board.piece_map.put_piece(piece.pos, piece)
			
		if !new_board.is_team_in_check(Team.PLAYER) and !new_board.is_team_in_check(Team.ENEMY_AI) and !enemy_can_mate_first(new_board):
			return new_board
	
	push_error("Failed to generate valid board after %d attempts" % retries)
	return board

static func enemy_can_mate_first(board: Board) -> bool:
	if Team.PLAYER.is_white():
		return false
	var b := board.duplicate()
	b.team_to_move = Team.ENEMY_AI
	return b.get_available_moves().any(func(move: Move):
		return move.is_check() and b.perform_move(move).get_match_result() == Match.Result.LOSE)

static func populate_classic_board(board: Board) -> Board:
	var new_board := board.duplicate()
	new_board.piece_map = BoardPieceMap.new()

	var back_row := [Piece.Type.ROOK, Piece.Type.KNIGHT, Piece.Type.BISHOP, Piece.Type.QUEEN, Piece.Type.KING, Piece.Type.BISHOP, Piece.Type.KNIGHT, Piece.Type.ROOK]
	# From black's side of the board, the king is left of the queen
	if not Team.PLAYER.is_white():
		back_row.reverse()

	# Player pieces
	for x in range(8):
		# back row
		var piece_type: Piece.Type = back_row[x]
		var piece = Piece.new(piece_type, Team.PLAYER, Vector2i(x, 7))
		new_board.piece_map.put_piece(piece.pos, piece)
		# pawns
		piece_type = Piece.Type.PAWN
		piece = Piece.new(piece_type, Team.PLAYER, Vector2i(x, 6))
		new_board.piece_map.put_piece(piece.pos, piece)

	# Enemy pieces
	for x in range(8):
		# back row
		var piece_type: Piece.Type = back_row[x]
		var piece = Piece.new(piece_type, Team.ENEMY_AI, Vector2i(x, 0))
		new_board.piece_map.put_piece(piece.pos, piece)
		# pawns
		piece_type = Piece.Type.PAWN
		piece = Piece.new(piece_type, Team.ENEMY_AI, Vector2i(x, 1))
		new_board.piece_map.put_piece(piece.pos, piece)

	return new_board
