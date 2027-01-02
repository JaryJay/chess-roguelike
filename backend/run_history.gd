class_name RunHistory

## Every roguelike run that has ended on this device, oldest first. Classic games aren't runs.

const VERSION := 1

enum Result { VICTORY, DEFEAT, CONCEDED }

class Entry:
	var result: Result
	var setup: GameSetup
	## The fight the run ended on
	var fight_number: int
	var stats: RunStats
	var ended_at: int

## Beside the saved run, so that tests which move that leave the player's history alone too.
## Not called get_path, which scripts already have and which returns this file instead.
static func save_path() -> String:
	return RunSave.path.get_basename() + "_history.json"

static func add(result: Result, setup: GameSetup, fight_number: int, stats: RunStats) -> void:
	if setup.classic_mode or setup.faction == null:
		return
	# Being killed just after this leaves the run saved, so it can end a second time
	var runs := _read().filter(func(run: Dictionary): return run.get("run_id") != stats.run_id)
	runs.append({
		"run_id": stats.run_id,
		"result": Result.find_key(result).to_lower(),
		"faction": setup.faction.name,
		"difficulty": setup.difficulty.name,
		"army": setup.piece_types.map(func(t: Piece.Type): return Piece.TYPE_TO_STRING[t]),
		"relics": RelicLibrary.from_flags(setup.relics).map(func(r: Relic): return r.id),
		"fight_number": fight_number,
		"stats": stats.to_dict(),
		"ended_at": int(Time.get_unix_time_from_system()),
	})
	_write(runs)

## For a saved run that is about to be replaced by a new one
static func add_abandoned(save: RunSave) -> void:
	var result := Result.CONCEDED
	# The player can leave after the last move, before the game has counted it
	var board_result := save.board.get_match_result() if save.board else Match.Result.IN_PROGRESS
	if board_result == Match.Result.LOSE:
		result = Result.DEFEAT
	elif board_result == Match.Result.WIN:
		save.stats.fights_won += 1
		if save.fight_number % GameSetup.BOSS_INTERVAL == 0:
			save.stats.bosses_defeated += 1
		if save.fight_number == last_fight():
			result = Result.VICTORY
	add(result, save.game_setup, save.fight_number, save.stats)

static func list() -> Array[Entry]:
	var entries: Array[Entry] = []
	for run: Dictionary in _read():
		var entry := _parse(run)
		if entry:
			entries.append(entry)
	return entries

static func last_fight() -> int:
	return GameSetup.BOSS_INTERVAL * Bosses.count()

## Null if it can't be shown, such as when its faction is no longer in the game
static func _parse(run: Dictionary) -> Entry:
	var faction := Config.factions.find_custom(func(f: Faction): return f.name == run.get("faction"))
	var difficulty := Config.difficulties.find_custom(func(d: Difficulty): return d.name == run.get("difficulty"))
	if faction == -1 or difficulty == -1 or not Result.has(str(run.get("result")).to_upper()):
		return null
	var entry := Entry.new()
	entry.result = Result[run["result"].to_upper()]
	entry.setup = GameSetup.new()
	entry.setup.faction = Config.factions[faction]
	entry.setup.difficulty = Config.difficulties[difficulty]
	for piece: String in run["army"]:
		if Piece.STRING_TO_TYPE.has(piece):
			entry.setup.piece_types.append(Piece.STRING_TO_TYPE[piece])
	for relic in RelicLibrary.relics:
		if relic.id in run["relics"]:
			entry.setup.relics |= relic.flag
	entry.fight_number = int(run["fight_number"])
	entry.stats = RunStats.from_dict(run["stats"])
	entry.ended_at = int(run["ended_at"])
	return entry

static func _read() -> Array:
	if not FileAccess.file_exists(save_path()):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path())) != OK or not json.data is Dictionary:
		return []
	var runs = json.data.get("runs")
	return runs.filter(func(run): return run is Dictionary) if runs is Array else []

static func _write(runs: Array) -> void:
	# Written elsewhere first, so that being killed halfway can't lose everything
	var temp_path := save_path() + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to save the run history: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"version": VERSION, "runs": runs}))
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp_path, save_path())
	if error != OK:
		push_error("Failed to save the run history: %s" % error_string(error))
