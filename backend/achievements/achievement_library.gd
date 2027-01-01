class_name AchievementLibrary

const PATH := "res://achievements.json"
const FAST_WIN_MOVES := 8

static var achievements: Array[Achievement] = []

static func load_achievements() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Array:
		push_error("Failed to load achievements.json")
		return
	achievements.clear()
	for entry: Dictionary in data:
		var achievement := Achievement.new()
		achievement.id = entry["id"]
		achievement.display_name = entry["display_name"]
		achievement.description = entry["description"]
		achievement.icon = entry["icon"]
		achievement.goal = entry.get("goal", 1)
		achievement.google_id = entry["google_id"]
		achievements.append(achievement)

static func find(id: String) -> Achievement:
	for achievement in achievements:
		if achievement.id == id:
			return achievement
	return null

## How much a finished fight adds to each achievement, by ID. `board` is the final position.
static func earned_in_fight(setup: GameSetup, stats: RunStats, record: GameRecord, board: Board) -> Dictionary[String, int]:
	var earned: Dictionary[String, int] = {
		"captures": stats.fight_captured(),
		"promotions": stats.fight_promotions(),
		"underpromotion": int(_player_moves(record).any(func(m: Move):
			return m.is_promotion() and m.get_promotion_type() != Piece.Type.QUEEN)),
	}
	if record.result == Match.Result.WIN:
		earned["pawn_mate"] = int(_is_pawn_mate(record, board))
		if setup.classic_mode:
			earned["classic_win"] = 1
		else:
			earned.merge(_earned_by_winning(setup, stats))
	for id: String in earned.keys():
		if earned[id] <= 0:
			earned.erase(id)
	return earned

static func _earned_by_winning(setup: GameSetup, stats: RunStats) -> Dictionary[String, int]:
	var earned: Dictionary[String, int] = {
		"first_win": 1,
		"wins": 1,
		"flawless": int(stats.fight_lost() == 0),
		"fast_win": int(stats.fight_moves() <= FAST_WIN_MOVES),
	}
	if setup.is_boss_fight:
		earned["boss_%d" % (setup.boss_index + 1)] = 1
		if setup.boss_index == Bosses.count() - 1:
			earned["run_%s" % setup.faction.name] = 1
			earned["run_master"] = int(setup.difficulty.name in ["master", "grandmaster"])
			earned["run_grandmaster"] = int(setup.difficulty.name == "grandmaster")
	return earned

static func _player_moves(record: GameRecord) -> Array[Move]:
	var moves: Array[Move] = []
	for i in record.moves.size():
		if record.start.team_to_move.is_player() == (i % 2 == 0):
			moves.append(record.moves[i])
	return moves

static func _is_pawn_mate(record: GameRecord, board: Board) -> bool:
	if record.moves.is_empty() or not board.is_team_in_check(Team.ENEMY_AI):
		return false
	var piece := board.piece_map.get_piece(record.moves.back().to)
	return piece != null and piece.team.is_player() and piece.type in [Piece.Type.PAWN, Piece.Type.BEROLINA]
