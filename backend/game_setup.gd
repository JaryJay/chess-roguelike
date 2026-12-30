class_name GameSetup

const BOSS_INTERVAL := 5

# Starting conditions

var classic_mode: bool = false

var faction: Faction = null
var difficulty: Difficulty = null

## Excluding king
var piece_types: Array[Piece.Type] = []
var enemy_credits: int = 0
## RuleSet.Relics flags
var relics: int = 0

var is_boss_fight: bool = false
var boss_index: int = -1

## Such as "2-3" for the third fight on the way to the second boss
static func fight_name(fight_number: int) -> String:
	return "%d-%d" % [(fight_number - 1) / BOSS_INTERVAL + 1, (fight_number - 1) % BOSS_INTERVAL + 1]

func _to_string() -> String:
	var piece_types_str: String = ""
	for piece_type in piece_types:
		piece_types_str += Piece.TYPE_TO_STRING[piece_type] + ", "
	if piece_types_str.length() >= 2:
		piece_types_str = piece_types_str.left(piece_types_str.length() - 2)
	return "GameSetup(piece_types: %s, enemy_credits: %d, is_boss_fight: %s)" % [piece_types_str, enemy_credits, is_boss_fight]
