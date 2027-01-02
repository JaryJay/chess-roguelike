extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	RelicLibrary.load_relics()
	Bosses.load_bosses()
	RunSave.path = "user://test_history.save"
	_clear()

	test_details()
	test_ending_twice()
	test_classic_games()
	test_abandoned_runs()
	test_unusable_files()
	test_time()
	await test_playing()
	_clear()

	print("TestRunHistory: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _clear() -> void:
	RunSave.delete()
	if FileAccess.file_exists(RunHistory.save_path()):
		DirAccess.remove_absolute(RunHistory.save_path())

func _create_setup() -> GameSetup:
	var setup := GameSetup.new()
	setup.faction = Config.factions[1]
	setup.difficulty = Config.difficulties[2]
	setup.piece_types = [Piece.Type.QUEEN, Piece.Type.BERSERKER]
	setup.relics = RuleSet.Relics.CROZIER | RuleSet.Relics.JANUS_MASK
	setup.enemy_credits = 500
	return setup

func _abandon(fight: int, board: Board) -> RunHistory.Entry:
	_clear()
	var save := RunSave.new()
	save.game_setup = _create_setup()
	save.fight_number = fight
	save.stats = RunStats.new()
	save.stats.fights_won = fight - 1
	save.player_is_white = true
	save.board = board
	RunHistory.add_abandoned(save)
	return RunHistory.list()[0]

## The side to move has been checkmated
func _checkmate(loser: Team) -> Board:
	var tiles: Array[Vector2i] = []
	for x in 8:
		for y in 8:
			tiles.append(Vector2i(x, y))
	var tile_map := BoardTileMap.new()
	tile_map.set_tiles(tiles)
	var winner: Team = Team.ENEMY_AI if loser == Team.PLAYER else Team.PLAYER
	var board := Board.new(tile_map)
	board.team_to_move = loser
	for piece: Array in [
			[Piece.Type.KING, loser, Vector2i(0, 0)],
			[Piece.Type.KING, winner, Vector2i(4, 4)],
			[Piece.Type.ROOK, winner, Vector2i(7, 0)],
			[Piece.Type.ROOK, winner, Vector2i(7, 1)]]:
		board.piece_map.put_piece(piece[2], Piece.new(piece[0], piece[1], piece[2]))
	return board

func test_details() -> void:
	_check(RunHistory.list().is_empty(), "details: starts out empty")
	var setup := _create_setup()
	var stats := RunStats.new()
	stats.fights_won = 6
	stats.captured = 41
	stats._started_at -= 90_000
	RunHistory.add(RunHistory.Result.DEFEAT, setup, 7, stats)
	RunHistory.add(RunHistory.Result.VICTORY, setup, 15, RunStats.new())
	var runs := RunHistory.list()
	_check(runs.size() == 2 and runs[1].result == RunHistory.Result.VICTORY, "details: the newest run is last")
	var run := runs[0]
	_check(run.result == RunHistory.Result.DEFEAT and run.fight_number == 7, "details: how it ended")
	_check(run.setup.faction == setup.faction and run.setup.difficulty == setup.difficulty, "details: faction and difficulty")
	_check(run.setup.piece_types == setup.piece_types and run.setup.relics == setup.relics, "details: army and relics")
	_check(run.stats.fights_won == 6 and run.stats.captured == 41 and run.stats.seconds() == 90, "details: stats")
	_check(absi(run.ended_at - int(Time.get_unix_time_from_system())) < 5, "details: date")

func test_ending_twice() -> void:
	_clear()
	var stats := RunStats.new()
	RunHistory.add(RunHistory.Result.DEFEAT, _create_setup(), 2, stats)
	RunHistory.add(RunHistory.Result.DEFEAT, _create_setup(), 2, stats)
	_check(RunHistory.list().size() == 1, "ending twice: counted once")

func test_classic_games() -> void:
	_clear()
	var setup := GameSetup.new()
	setup.classic_mode = true
	setup.difficulty = Config.difficulties[0]
	RunHistory.add(RunHistory.Result.DEFEAT, setup, 1, RunStats.new())
	_check(RunHistory.list().is_empty(), "classic games: not runs")

func test_abandoned_runs() -> void:
	_check(_abandon(3, null).result == RunHistory.Result.CONCEDED, "abandoned: between fights")
	_check(_abandon(3, _checkmate(Team.PLAYER)).result == RunHistory.Result.DEFEAT, "abandoned: after losing")
	var run := _abandon(3, _checkmate(Team.ENEMY_AI))
	_check(run.result == RunHistory.Result.CONCEDED and run.stats.fights_won == 3, "abandoned: after winning a fight")
	run = _abandon(15, _checkmate(Team.ENEMY_AI))
	_check(run.result == RunHistory.Result.VICTORY and run.stats.bosses_defeated == 1, "abandoned: after beating the last boss")

func test_unusable_files() -> void:
	for content: String in ["", "junk", "[]", '{"runs": 3}', '{"runs": [3, {"faction": "gone"}]}']:
		var file := FileAccess.open(RunHistory.save_path(), FileAccess.WRITE)
		file.store_string(content)
		file.close()
		_check(RunHistory.list().is_empty(), "unusable file: ignored", content)
	RunHistory.add(RunHistory.Result.DEFEAT, _create_setup(), 1, RunStats.new())
	_check(RunHistory.list().size() == 1, "unusable file: runs can still be added")

func test_time() -> void:
	var times := [45, 125, 7500].map(RunHistoryScreen.format_time)
	_check(times == ["45s", "2m", "2h 5m"], "time: readable", str(times))

func test_playing() -> void:
	_clear()
	Settings.asked_to_share_data = true
	Settings.share_data = false
	# Games add themselves to the root, which is still busy adding this node
	await get_tree().process_frame
	for i in 2:
		var game: Game = load("res://frontend/game.tscn").instantiate()
		get_tree().root.add_child(game)
		game.init_with_game_setup(_create_setup())
		await get_tree().process_frame
		if i == 1:
			_check(RunHistory.list().size() == 1, "playing: starting over keeps the old run")
			game._finish_run("defeat")
			_check(RunHistory.list().size() == 2 and RunHistory.list()[1].result == RunHistory.Result.DEFEAT, "playing: a finished run is kept")
		game.queue_free()
		await get_tree().process_frame
		GameCamera._instance = null
