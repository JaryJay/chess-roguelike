class_name Relic extends Reward

var id: String
var flag: RuleSet.Relics
## Only offered to armies with at least one of these. Empty if it suits any army.
var needs_any: Array[Piece.Type] = []

func get_kind() -> Kind:
	return Kind.RELIC

func is_applicable(game_setup: GameSetup) -> bool:
	if game_setup.relics & flag:
		return false
	return needs_any.is_empty() or needs_any.any(func(t: Piece.Type): return game_setup.piece_types.has(t))

func apply(game_setup: GameSetup, _outcome: int = -1) -> void:
	game_setup.relics |= flag
