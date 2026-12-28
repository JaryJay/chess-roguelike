class_name TestRunSave extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	RunSave.path = "user://test_run.save"

	test_no_save()
	test_run_details()
	test_board()
	test_en_passant()
	test_repetition()
	test_finished_match()
	test_unusable_saves()
	RunSave.delete()

	print("TestRunSave: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _create_save(board: Board = null) -> RunSave:
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[2]
	save.game_setup.faction = Config.factions[1]
	save.game_setup.piece_types = [Piece.Type.QUEEN, Piece.Type.BERSERKER]
	save.game_setup.enemy_credits = 1675
	save.fight_number = 4
	save.stats = RunStats.new()
	save.stats.moves = 30
	save.stats._started_at -= 90_000
	save.player_is_white = false
	save.board = board
	return save

func _reload(board: Board) -> Board:
	_create_save(board).write()
	return RunSave.read().board

func _classic_board() -> Board:
	return PiecesGenerator.populate_classic_board(TilesGenerator.generate_classic_board())

func _play(b: Board, from: Vector2i, to: Vector2i) -> Board:
	for move in b.get_available_moves_from(from):
		if move.to == to:
			return b.perform_move(move)
	_check(false, "move %s -> %s is available" % [from, to])
	return b

func _describe_moves(b: Board) -> String:
	return str(b.get_available_moves())

func test_no_save() -> void:
	RunSave.delete()
	_check(RunSave.read() == null, "no save: nothing to continue")

func test_run_details() -> void:
	var save := _create_save()
	save.rewards = [Rewards.rewards[3], Rewards.rewards[0]]
	save.write()
	var loaded := RunSave.read()
	_check(str(loaded.game_setup) == str(save.game_setup), "run: army and credits")
	_check(loaded.game_setup.difficulty == Config.difficulties[2], "run: difficulty")
	_check(loaded.game_setup.faction == Config.factions[1], "run: faction")
	_check(loaded.fight_number == 4 and not loaded.player_is_white, "run: fight and side")
	_check(loaded.stats.moves == 30 and loaded.stats.seconds() == 90, "run: stats")
	_check(loaded.board == null and loaded.rewards == save.rewards, "run: offered rewards")

func test_board() -> void:
	for i in 20:
		var enemies := PiecesGenerator.generate_piece_types(1500)
		var army: Array[Piece.Type] = [Piece.Type.QUEEN, Piece.Type.PAWN, Piece.Type.BEROLINA]
		var b := PiecesGenerator.populate_board(TilesGenerator.generate_board(5 + enemies.size()), army, enemies)
		for turn in 6:
			if not b.is_match_over():
				b = b.perform_move(b.get_available_moves().pick_random())
		var loaded := _reload(b)
		var same := loaded.hash() == b.hash() and loaded.turn_number == b.turn_number \
			and loaded.position_counts == b.position_counts \
			and loaded.tile_map.get_all_tiles() == b.tile_map.get_all_tiles() \
			and loaded.previous_boards.size() == b.previous_boards.size() \
			and _describe_moves(loaded) == _describe_moves(b)
		_check(same, "board: identical after a random opening")

func test_en_passant() -> void:
	var b := _classic_board()
	b = _play(b, Vector2i(4, 6), Vector2i(4, 4))
	b = _play(b, Vector2i(0, 1), Vector2i(0, 2))
	b = _play(b, Vector2i(4, 4), Vector2i(4, 3))
	b = _play(b, Vector2i(3, 1), Vector2i(3, 3))
	var captures := _reload(b).get_available_moves_from(Vector2i(4, 3)).filter(
		func(m: Move): return m.is_en_passant())
	_check(captures.size() == 1, "en passant: still possible after loading")

func test_repetition() -> void:
	var b := _classic_board()
	for i in 3:
		b = _reload(b)
		b = _play(b, Vector2i(6, 7), Vector2i(5, 5))
		b = _play(b, Vector2i(6, 0), Vector2i(5, 2))
		b = _reload(b)
		b = _play(b, Vector2i(5, 5), Vector2i(6, 7))
		b = _play(b, Vector2i(5, 2), Vector2i(6, 0))
	_check(b.get_match_result() == Match.Result.DRAW_THREEFOLD_REPETITION, "repetition: counted across saves")

func test_finished_match() -> void:
	var b := _classic_board()
	b = _play(b, Vector2i(5, 6), Vector2i(5, 5))
	b = _play(b, Vector2i(4, 1), Vector2i(4, 3))
	b = _play(b, Vector2i(6, 6), Vector2i(6, 4))
	b = _play(b, Vector2i(3, 0), Vector2i(7, 4))
	_check(_reload(b).get_match_result() == Match.Result.LOSE, "finished match: a loss is still a loss")

func test_unusable_saves() -> void:
	_create_save().write()
	var file := FileAccess.open(RunSave.path, FileAccess.READ)
	var data: Dictionary = file.get_var()
	data["version"] = RunSave.VERSION + 1
	for content: PackedByteArray in [PackedByteArray(), var_to_bytes(data), var_to_bytes("junk")]:
		file = FileAccess.open(RunSave.path, FileAccess.WRITE)
		file.store_32(content.size())
		file.store_buffer(content)
		file.close()
		_check(RunSave.read() == null, "unusable save: ignored")
