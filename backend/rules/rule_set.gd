class_name RuleSet

## The rules of one fight: how every piece moves with the player's relics

# Replay codes and saves store these, so never renumber them
enum Relics {
	POCKET_WATCH = 1,
	CROZIER = 2,
	FOUR_LEAF_CLOVER = 4,
	SEVEN_LEAGUE_BOOTS = 8,
	LAUREL_WREATH = 16,
	JANUS_MASK = 32,
	THERAPY_COUCH = 64,
}
const ALL_RELICS := 127
const CROZIER_BISHOP_WORTH := 4.5

static var _standard: RuleSet = null

var relics: int
var _player_moves: Dictionary[Piece.Type, Array] = {}
var _enemy_moves: Dictionary[Piece.Type, Array] = {}

static func standard() -> RuleSet:
	if not _standard:
		_standard = RuleSet.new(0)
	return _standard

func _init(_relics: int) -> void:
	relics = _relics
	for type: Piece.Type in PieceRules.piece_type_to_rules:
		var rule := PieceRules.get_rule(type)
		_player_moves[type] = rule.player_moves.duplicate()
		_enemy_moves[type] = rule.enemy_moves.duplicate()

	const NEVER := PieceMoveAbility.CaptureMode.NEVER
	if has(Relics.CROZIER):
		for dir: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			_player_moves[Piece.Type.BISHOP].append(PieceMoveAbility.new(dir, 1))
	# Pawns get their longer steps in Piece
	if has(Relics.SEVEN_LEAGUE_BOOTS):
		var berolina := _player_moves[Piece.Type.BEROLINA]
		for i in berolina.size():
			var move: PieceMoveAbility = berolina[i]
			berolina[i] = PieceMoveAbility.new(move.dir, move.first_move_dist, -1, move.capture_mode)
	if has(Relics.JANUS_MASK):
		_player_moves[Piece.Type.PAWN].append(PieceMoveAbility.new(Vector2i.DOWN, 1, -1, NEVER))
		for dir: Vector2i in [Vector2i(-1, 1), Vector2i(1, 1)]:
			_player_moves[Piece.Type.BEROLINA].append(PieceMoveAbility.new(dir, 1, -1, NEVER))
	if has(Relics.THERAPY_COUCH):
		_player_moves[Piece.Type.BERSERKER] = _player_moves[Piece.Type.QUEEN]
		_enemy_moves[Piece.Type.BERSERKER] = _enemy_moves[Piece.Type.QUEEN]

func has(relic: Relics) -> bool:
	return relics & relic != 0

func get_moves(type: Piece.Type, team: Team) -> Array[PieceMoveAbility]:
	return _player_moves[type] if team.is_player() else _enemy_moves[type]

func pawns_always_double_step(team: Team) -> bool:
	return team.is_player() and has(Relics.SEVEN_LEAGUE_BOOTS)

func can_pawns_go_back(team: Team) -> bool:
	return team.is_player() and has(Relics.JANUS_MASK)

func has_strong_bishops(team: Team) -> bool:
	return team.is_player() and has(Relics.CROZIER)

func get_worth(piece: Piece) -> float:
	if piece.type == Piece.Type.BERSERKER and has(Relics.THERAPY_COUCH):
		return 9.0
	if piece.type == Piece.Type.BISHOP and has_strong_bishops(piece.team):
		return CROZIER_BISHOP_WORTH
	return piece.get_worth()
