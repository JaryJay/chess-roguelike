class_name MovePattern

## Uses the real move code on a small empty board, so hard-coded moves (like the pawn's) are included.

const SIZE := 7
const CENTER := Vector2i(SIZE >> 1, SIZE >> 1)

const MOVE := 1
const CAPTURE := 2
const FIRST_MOVE_ONLY := 4

var squares: Dictionary[Vector2i, int] = {}
var unbounded_dirs: Array[Vector2i] = []
var promotes: bool = false

static func compute(piece_type: Piece.Type, team: Team = Team.PLAYER) -> MovePattern:
	assert(SIZE <= Config.max_board_size, "Move diagram grid must fit on the board")
	var pattern := MovePattern.new()
	var rule := PieceRules.get_rule(piece_type)
	pattern.promotes = rule.can_promote
	for ability in rule.get_moves(team):
		if ability.dist >= SIZE:
			pattern.unbounded_dirs.append(ability.dir)

	# The king is left out: castling needs rooks.
	var check_first_move := rule.tracks_moved and not rule.is_king

	var later_moves := _find_squares(piece_type, team, Piece.MOVED)
	var first_moves := _find_squares(piece_type, team, 0) if check_first_move else later_moves
	for offset in first_moves:
		var flags: int = first_moves[offset]
		var later_flags: int = later_moves.get(offset, 0)
		if later_flags == 0:
			flags |= FIRST_MOVE_ONLY
		pattern.squares[offset] = flags | later_flags
	for offset in later_moves:
		if not pattern.squares.has(offset):
			pattern.squares[offset] = later_moves[offset]
	return pattern

static func _find_squares(piece_type: Piece.Type, team: Team, info: int) -> Dictionary[Vector2i, int]:
	var found: Dictionary[Vector2i, int] = {}

	for move in _moves_on_board(piece_type, team, info, null):
		if not move.is_capture():
			found[move.to - CENTER] = found.get(move.to - CENTER, 0) | MOVE

	# One enemy at a time, so sliding pieces show captures at any distance
	for y in SIZE:
		for x in SIZE:
			var target := Vector2i(x, y)
			if target == CENTER:
				continue
			for move in _moves_on_board(piece_type, team, info, target):
				if move.to == target and move.is_capture():
					found[target - CENTER] = found.get(target - CENTER, 0) | CAPTURE
					break
	return found

static func _moves_on_board(piece_type: Piece.Type, team: Team, info: int, enemy_pos: Variant) -> Array[Move]:
	var b := Board.new()
	var tiles: Array[Vector2i] = []
	for y in SIZE:
		for x in SIZE:
			tiles.append(Vector2i(x, y))
	b.tile_map.set_tiles(tiles)
	var piece := Piece.new(piece_type, team, CENTER, info)
	b.piece_map.put_piece(CENTER, piece)
	if enemy_pos != null:
		b.piece_map.put_piece(enemy_pos, Piece.new(Piece.Type.PAWN, team.opponent(), enemy_pos))
	return piece.get_available_moves(b)
