class_name PieceRule

var tags: Array[String]
var credit_cost: int
## How often enemy armies and rewards include the piece, relative to a normal piece at 1
var frequency: float
## Move abilities in board coordinates for each side. Player pieces face up the
## board (-y) and enemy pieces face down (+y), so the two lists differ only for
## pieces with asymmetric moves.
var player_moves: Array[PieceMoveAbility]
var enemy_moves: Array[PieceMoveAbility]

var is_king: bool
var is_pawn: bool
## Pieces with the "promotes" tag promote when they reach the far edge
var can_promote: bool
## Pieces with the "puppeteer" tag can move a neighboring enemy instead of themselves
var is_puppeteer: bool
## Whether the piece needs its MOVED flag tracked (for castling or first-move bonuses)
var tracks_moved: bool

## `relative_moves` use pieces.json's team-relative convention: +x is right and
## +y is forward, from the point of view of the team that owns the piece.
func _init(_tags: Array[String], relative_moves: Array[PieceMoveAbility], _credit_cost: int, _frequency: float = 1.0) -> void:
	tags = _tags
	credit_cost = _credit_cost
	frequency = _frequency
	player_moves = []
	enemy_moves = []
	for move in relative_moves:
		# Player "forward" is -y on the board, so flip
		player_moves.append(move.flipped_y())
		# Enemy "forward" is +y on the board, which already matches
		enemy_moves.append(move)
	is_king = tags.has("king")
	is_pawn = tags.has("pawn")
	can_promote = tags.has("promotes")
	is_puppeteer = tags.has("puppeteer")
	tracks_moved = _compute_tracks_moved()

func get_moves(team: Team) -> Array[PieceMoveAbility]:
	return player_moves if team.is_player() else enemy_moves

func _compute_tracks_moved() -> bool:
	if tags.has("king") or tags.has("pawn") or tags.has("castles"):
		return true
	for move in player_moves:
		if move.has_first_move_bonus():
			return true
	return false
