class_name RunSave

## The single run in progress, saved after every move and between fights

# Bump whenever old saves can no longer be read, which includes renumbering Piece.Type
const VERSION := 1

static var path := "user://run.save"

var game_setup: GameSetup
var fight_number: int
var stats: RunStats
var player_is_white: bool
## Null between fights. Can be a finished match, if its result hasn't been handled yet.
var board: Board = null
## How the current fight got to `board`. Null whenever that is, and in older saves.
var record: GameRecord = null
## Whether the Pocket Watch was used in the current fight
var used_pocket_watch := false
## The rewards or relics to choose from, empty unless the player is choosing one
var rewards: Array[Reward] = []

func write() -> void:
	var data := {
		"version": VERSION,
		"classic_mode": game_setup.classic_mode,
		"faction": game_setup.faction.name if game_setup.faction else "",
		"difficulty": game_setup.difficulty.name,
		"piece_types": game_setup.piece_types,
		"enemy_credits": game_setup.enemy_credits,
		"relics": game_setup.relics,
		"used_pocket_watch": used_pocket_watch,
		"fight_number": fight_number,
		"stats": stats.to_dict(),
		"player_is_white": player_is_white,
		"board": _board_to_dict(board) if board else {},
		"record": record.to_code() if record else "",
		"rewards": rewards.map(func(r: Reward): return r.display_name),
	}
	# Written elsewhere first, so that being killed halfway can't ruin the existing save
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to save the run: %s" % error_string(FileAccess.get_open_error()))
		return
	# Not JSON, which would round the 64-bit position hashes
	file.store_var(data)
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp_path, path)
	if error != OK:
		push_error("Failed to save the run: %s" % error_string(error))

## Null if there is no usable save
static func read() -> RunSave:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var data = file.get_var() if file.get_length() > 0 else null
	file.close()
	if not data is Dictionary or data.get("version") != VERSION:
		return null

	var difficulty := Config.difficulties.find_custom(func(d: Difficulty): return d.name == data["difficulty"])
	if difficulty == -1:
		return null
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.classic_mode = data["classic_mode"]
	save.game_setup.difficulty = Config.difficulties[difficulty]
	var faction := Config.factions.find_custom(func(f: Faction): return f.name == data["faction"])
	if faction != -1:
		save.game_setup.faction = Config.factions[faction]
	save.game_setup.piece_types.assign(data["piece_types"])
	save.game_setup.enemy_credits = data["enemy_credits"]
	# Missing from older saves
	save.game_setup.relics = data.get("relics", 0)
	save.used_pocket_watch = data.get("used_pocket_watch", false)
	save.fight_number = data["fight_number"]
	save.stats = RunStats.from_dict(data["stats"])
	save.player_is_white = data["player_is_white"]
	if not data["board"].is_empty():
		save.board = _board_from_dict(data["board"], RuleSet.new(save.game_setup.relics))
		save.record = GameRecord.from_code(data.get("record", ""))
	for reward_name: String in data["rewards"]:
		for reward: Reward in Rewards.rewards + RelicLibrary.relics:
			if reward.display_name == reward_name:
				save.rewards.append(reward)
	return save

static func delete() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

static func _board_to_dict(b: Board) -> Dictionary:
	var data := _position_to_dict(b)
	data["tiles"] = b.tile_map.get_all_tiles()
	data["turn_number"] = b.turn_number
	data["position_counts"] = b.position_counts
	# En passant depends on the previous position
	data["previous"] = b.previous_boards.map(_position_to_dict)
	return data

static func _board_from_dict(data: Dictionary, rules: RuleSet) -> Board:
	var tiles: Array[Vector2i] = []
	tiles.assign(data["tiles"])
	var tile_map := BoardTileMap.new()
	tile_map.set_tiles(tiles)
	var b := _position_from_dict(data, tile_map, rules)
	b.turn_number = data["turn_number"]
	b.position_counts = data["position_counts"]
	for previous: Dictionary in data["previous"]:
		b.previous_boards.append(_position_from_dict(previous, tile_map, rules))
	return b

static func _position_to_dict(b: Board) -> Dictionary:
	return {
		"player_to_move": b.team_to_move.is_player(),
		"pieces": b.piece_map.get_all_pieces().map(
			func(p: Piece): return [p.type, p.team.is_player(), p.pos, p.info]),
	}

static func _position_from_dict(data: Dictionary, tile_map: BoardTileMap, rules: RuleSet) -> Board:
	var b := Board.new(tile_map, null, rules)
	b.team_to_move = Team.PLAYER if data["player_to_move"] else Team.ENEMY_AI
	for p: Array in data["pieces"]:
		b.piece_map.put_piece(p[2], Piece.new(p[0], Team.PLAYER if p[1] else Team.ENEMY_AI, p[2], p[3]))
	return b
