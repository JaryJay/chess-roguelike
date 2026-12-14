class_name MovePattern

## Where a piece can move, for drawing a move diagram. Found by putting the
## piece (owned by the player, so "forward" is up) in the middle of a small
## empty board and asking for its moves. That uses the real move code, so it
## also covers moves that aren't in pieces.json, such as the pawn's.

## Grid width and height. Odd, so the piece sits in the middle.
const SIZE := 7
const CENTER := Vector2i(SIZE >> 1, SIZE >> 1)

## Flags for each square
const MOVE := 1
const CAPTURE := 2
## The square can only be used on the piece's first move
const FIRST_MOVE_ONLY := 4

## Square offset from the piece -> flags. Squares the piece can't reach are left out.
var squares: Dictionary[Vector2i, int] = {}
## Directions (one step, board coordinates) the piece can slide along without a
## distance limit, so the line carries on past the edge of the grid
var unbounded_dirs: Array[Vector2i] = []
var promotes: bool = false

static func compute(piece_type: Piece.Type) -> MovePattern:
	assert(SIZE <= Config.max_board_size, "Move diagram grid must fit on the board")
	var pattern := MovePattern.new()
	var rule := PieceRules.get_rule(piece_type)
	pattern.promotes = rule.can_promote()
	for ability in rule.get_moves(Team.PLAYER):
		if ability.dist >= SIZE:
			pattern.unbounded_dirs.append(ability.dir)

	# Only pieces that track a first move have one that differs. The king is
	# left out: castling needs rooks, which this diagram doesn't have.
	var check_first_move := rule.tracks_moved() and not rule.tags.has("king")

	var later_moves := _find_squares(piece_type, Piece.MOVED)
	var first_moves := _find_squares(piece_type, 0) if check_first_move else later_moves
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

## Offsets the piece can move to or capture on, with MOVE / CAPTURE flags
static func _find_squares(piece_type: Piece.Type, info: int) -> Dictionary[Vector2i, int]:
	var found: Dictionary[Vector2i, int] = {}

	# Moves onto empty squares
	for move in _moves_on_board(piece_type, info, null):
		if not move.is_capture():
			found[move.to - CENTER] = found.get(move.to - CENTER, 0) | MOVE

	# Captures: try an enemy on each square on its own, so pieces that slide
	# can capture at any distance, not just next to them
	for y in SIZE:
		for x in SIZE:
			var target := Vector2i(x, y)
			if target == CENTER:
				continue
			for move in _moves_on_board(piece_type, info, target):
				if move.to == target and move.is_capture():
					found[target - CENTER] = found.get(target - CENTER, 0) | CAPTURE
					break
	return found

static func _moves_on_board(piece_type: Piece.Type, info: int, enemy_pos: Variant) -> Array[Move]:
	var b := Board.new()
	var tiles: Array[Vector2i] = []
	for y in SIZE:
		for x in SIZE:
			tiles.append(Vector2i(x, y))
	b.tile_map.set_tiles(tiles)
	var piece := Piece.new(piece_type, Team.PLAYER, CENTER, info)
	b.piece_map.put_piece(CENTER, piece)
	if enemy_pos != null:
		b.piece_map.put_piece(enemy_pos, Piece.new(Piece.Type.PAWN, Team.ENEMY_AI, enemy_pos))
	return piece.get_available_moves(b)
