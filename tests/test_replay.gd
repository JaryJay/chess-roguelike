class_name TestReplay extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

var _passed := 0
var _failed := 0

func _ready() -> void:
	seed(1)
	Config.load_config()
	PieceRules.load_pieces()
	Bosses.load_bosses()
	ReplayLibrary.dir = "user://test_replays"
	_clear_library()

	test_random_games()
	test_special_moves()
	test_puppet_moves()
	test_original_board_is_kept()
	test_concede()
	test_illegal_moves()
	test_chat_messages()
	test_damaged_codes()
	test_hostile_codes()
	test_run_save()
	test_library()
	await test_stepping()
	await test_sharing()
	test_deleting()
	_clear_library()

	print("TestReplay: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _clear_library() -> void:
	for file_name in DirAccess.get_files_at(ReplayLibrary.dir) if DirAccess.dir_exists_absolute(ReplayLibrary.dir) else PackedStringArray():
		DirAccess.remove_absolute(ReplayLibrary.dir.path_join(file_name))

func _create_record(board: Board) -> GameRecord:
	var setup := GameSetup.new()
	setup.difficulty = Config.difficulties[1]
	setup.faction = Config.factions[2]
	return GameRecord.create(setup, 7, board)

func _random_board() -> Board:
	var enemies := PiecesGenerator.generate_piece_types(1500)
	var army: Array[Piece.Type] = [Piece.Type.QUEEN, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.BEROLINA]
	return PiecesGenerator.populate_board(TilesGenerator.generate_board(6 + enemies.size()), army, enemies)

func _classic_board() -> Board:
	return PiecesGenerator.populate_classic_board(TilesGenerator.generate_classic_board())

## Plays random moves, preferring promotions so that they come up often enough
func _play_randomly(record: GameRecord, max_moves: int) -> Array[Board]:
	var boards: Array[Board] = [record.start]
	while boards.size() <= max_moves and not boards[-1].is_match_over():
		var moves := boards[-1].get_available_moves()
		var promotions := moves.filter(func(m: Move): return m.is_promotion())
		var move: Move = moves.pick_random() if promotions.is_empty() else promotions.pick_random()
		record.moves.append(move)
		boards.append(boards[-1].perform_move(move))
	record.result = boards[-1].get_match_result()
	return boards

func test_puppet_moves() -> void:
	var puppet_moves := 0
	var ok := true
	for i in 10:
		var army: Array[Piece.Type] = [Piece.Type.JESTER, Piece.Type.JESTER, Piece.Type.JESTER, Piece.Type.ROOK]
		var record := _create_record(PiecesGenerator.populate_board(TilesGenerator.generate_board(10), army, army))
		var boards: Array[Board] = [record.start]
		while boards.size() <= 80 and not boards[-1].is_match_over():
			var moves := boards[-1].get_available_moves()
			var puppets := moves.filter(func(m: Move): return m.is_puppet())
			var move: Move = moves.pick_random() if puppets.is_empty() else puppets.pick_random()
			puppet_moves += int(move.is_puppet())
			record.moves.append(move)
			boards.append(boards[-1].perform_move(move))
		record.result = boards[-1].get_match_result()
		var replayed := GameRecord.from_code(record.to_code()).replay()
		ok = ok and replayed.size() == boards.size() and replayed[-1].hash() == boards[-1].hash()
	_check(ok and puppet_moves > 0, "games with puppet moves can be replayed", "%d puppet moves" % puppet_moves)

func _play(record: GameRecord, squares: Array) -> void:
	for pair: Array in squares:
		record.moves.append(Move.new(pair[0], pair[1]))

func _hashes(boards: Array[Board]) -> Array:
	return boards.map(func(b: Board): return b.hash())

func test_random_games() -> void:
	var promotions := 0
	var longest := 0
	for i in 20:
		var record := _create_record(_random_board())
		var boards := _play_randomly(record, 150)
		promotions += record.moves.filter(func(m: Move): return m.is_promotion()).size()
		longest = maxi(longest, record.share_text().length())
		var loaded := GameRecord.from_code(record.to_code())
		_check(loaded != null and _hashes(loaded.replay()) == _hashes(boards) and loaded.result == record.result \
			and loaded.start.tile_map.get_all_tiles() == record.start.tile_map.get_all_tiles() \
			and loaded.headline() == record.headline() and loaded.details() == record.details() \
			and loaded.to_code() == record.to_code(), "random game %d: survives being shared" % i)
	_check(promotions > 0, "random games: included promotions")
	_check(longest < 2000, "random games: fit in a Discord message", str(longest))

func test_special_moves() -> void:
	var record := _create_record(_classic_board())
	_play(record, [
		[Vector2i(4, 6), Vector2i(4, 4)], [Vector2i(0, 1), Vector2i(0, 2)],
		[Vector2i(4, 4), Vector2i(4, 3)], [Vector2i(3, 1), Vector2i(3, 3)],
		[Vector2i(4, 3), Vector2i(3, 2)], [Vector2i(0, 2), Vector2i(0, 3)],
		[Vector2i(6, 7), Vector2i(5, 5)], [Vector2i(0, 3), Vector2i(0, 4)],
		[Vector2i(5, 7), Vector2i(4, 6)], [Vector2i(1, 1), Vector2i(1, 2)],
		[Vector2i(4, 7), Vector2i(6, 7)],
	])
	var boards := GameRecord.from_code(record.to_code()).replay()
	_check(boards.size() == 12, "special moves: all legal")
	if boards.size() != 12:
		return
	_check(not boards[5].piece_map.has_piece(Vector2i(3, 3)), "special moves: en passant captures")
	_check(boards[11].piece_map.get_piece(Vector2i(5, 7)).type == Piece.Type.ROOK, "special moves: castling moves the rook")

func test_original_board_is_kept() -> void:
	var record := _create_record(_classic_board())
	var boards := _play_randomly(record, 10)
	record.replay()
	_check(boards[-1].previous_boards.size() == 5, "replaying: leaves the fight's own history alone")

func test_concede() -> void:
	var record := _create_record(_classic_board())
	_play_randomly(record, 5)
	record.result = Match.Result.LOSE
	_check(record.replay().is_empty(), "result: can't be made up")
	record.conceded = true
	var loaded := GameRecord.from_code(record.to_code())
	_check(loaded.conceded and loaded.replay().size() == 6, "concede: still replayable")
	_check(loaded.headline() == "Conceded after 3 moves", "concede: headline", loaded.headline())

func test_illegal_moves() -> void:
	for squares: Array in [
		[Vector2i(4, 6), Vector2i(4, 2)], [Vector2i(4, 4), Vector2i(4, 3)],
		[Vector2i(4, 1), Vector2i(4, 2)], [Vector2i(4, 7), Vector2i(11, 11)],
	]:
		var record := _create_record(_classic_board())
		_play(record, [squares])
		_check(GameRecord.from_code(record.to_code()).replay().is_empty(), "illegal move: %s" % [squares])

func test_chat_messages() -> void:
	var record := _create_record(_random_board())
	_play_randomly(record, 30)
	for text: String in ["%s", "look at this!!\n\n%s\n\nlol", "> %s", "`%s`", "CR1-nope and %s."]:
		var found := GameRecord.from_code(text % record.share_text())
		_check(found != null and found.to_code() == record.to_code(), "chat message: %s" % text.c_escape())

func test_damaged_codes() -> void:
	var record := _create_record(_random_board())
	_play_randomly(record, 30)
	var code := record.to_code()
	_check(GameRecord.from_code("") == null, "damaged: empty")
	_check(GameRecord.from_code("CR1-") == null, "damaged: only a prefix")
	_check(GameRecord.from_code("CR1-AAAA") == null, "damaged: too short")
	var accepted := 0
	for length in range(4, code.length()):
		if GameRecord.from_code(code.left(length)):
			accepted += 1
	_check(accepted == 0, "damaged: cut off anywhere", str(accepted))

## Codes made to pass the checksum, which nothing in the game would create
func test_hostile_codes() -> void:
	var record := _create_record(_random_board())
	_play_randomly(record, 30)
	var original := record._to_bytes()
	var error_counter := ErrorCounter.new()
	OS.add_logger(error_counter)
	for i in 1500:
		var bytes := original.duplicate()
		if i % 3 == 0:
			bytes = bytes.slice(0, 1 + randi() % bytes.size())
		for j in 1 + randi() % 4:
			bytes[randi() % bytes.size()] = randi() % 256
		bytes.append_array(GameRecord._checksum(bytes))
		var loaded := GameRecord.from_code(GameRecord.CODE_PREFIX + Marshalls.raw_to_base64(bytes))
		if loaded:
			loaded.replay()
			loaded.share_text()
	OS.remove_logger(error_counter)
	_check(error_counter.errors.is_empty(), "hostile codes: no errors", "%d, first: %s" % [error_counter.errors.size(), error_counter.errors.slice(0, 1)])

func test_run_save() -> void:
	RunSave.path = "user://test_replay_run.save"
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[0]
	save.fight_number = 1
	save.stats = RunStats.new()
	save.record = _create_record(_classic_board())
	var boards := _play_randomly(save.record, 12)
	save.board = boards[-1]
	save.write()
	var loaded := RunSave.read()
	_check(loaded.record.moves.size() == 12 and _hashes(loaded.record.replay())[-1] == loaded.board.hash(),
		"run save: keeps the moves so far")
	RunSave.delete()

func test_library() -> void:
	var mine := _create_record(_random_board())
	_play_randomly(mine, 20)
	var theirs := _create_record(_random_board())
	_play_randomly(theirs, 20)
	_check(ReplayLibrary.list().is_empty() and not ReplayLibrary.has(mine), "library: starts empty")
	ReplayLibrary.save(mine, false)
	ReplayLibrary.save(theirs, true)
	ReplayLibrary.save(theirs, true)
	_check(ReplayLibrary.list().size() == 2, "library: no duplicates")
	_check(ReplayLibrary.find(theirs).shared and not ReplayLibrary.find(mine).shared, "library: knows which were shared")
	ReplayLibrary.save(mine, true)
	_check(not ReplayLibrary.find(mine).shared, "library: pasting my own game keeps it mine")
	var file := FileAccess.open(ReplayLibrary.dir.path_join("junk.json"), FileAccess.WRITE)
	file.store_string("[1, 2")
	file.close()
	ReplayLibrary.delete(theirs)
	_check(ReplayLibrary.list().size() == 1, "library: deletes, and skips unreadable files")

func test_stepping() -> void:
	add_child(load("res://frontend/camera/game_camera.tscn").instantiate())
	var node: BoardNode = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(node)
	var record := _create_record(_random_board())
	_play_randomly(record, 120)
	var boards := record.replay()
	node.init_with_replay(boards[0])
	node.start_replaying(500)
	var last := boards.size() - 1
	var steps: Array = range(1, last + 1) + range(last - 1, -1, -1) + [last, 0, last / 2, 0]
	var wrong := 0
	var wrong_marks := 0
	for i: int in steps:
		node.show_position(boards[i], record.moves[i - 1] if i > 0 else null)
		await get_tree().process_frame
		var shown := node.piece_nodes.get_all_piece_nodes().map(func(n: PieceNode): return n.piece())
		var expected := boards[i].piece_map.get_all_pieces()
		if shown.size() != expected.size() or not expected.all(func(p: Piece): return p in shown):
			wrong += 1
		var marked := node.tile_nodes.get_all_tile_nodes().filter(func(t: TileNode): return t._is_last_move).size()
		if marked != (2 if i > 0 else 0) or node.check_glow.is_lit != boards[i].is_team_in_check(boards[i].team_to_move):
			wrong_marks += 1
	_check(wrong == 0, "stepping: pieces always match the board", str(wrong))
	_check(wrong_marks == 0, "stepping: the last move and check match the board", str(wrong_marks))
	var camera_offset := GameCamera.get_instance().position
	get_viewport().size_changed.emit()
	await get_tree().create_timer(1.0).timeout
	_check(GameCamera.get_instance().position.is_equal_approx(camera_offset), "stepping: resizing keeps room for the panel")
	await get_tree().create_timer(4.0).timeout
	var misplaced := node.piece_nodes.get_all_piece_nodes().filter(
		func(n: PieceNode): return not n.position.is_equal_approx(n.calculate_target_position()) or n.modulate != Color.WHITE)
	_check(misplaced.is_empty(), "stepping: every piece ends up on its square", str(misplaced))
	node.free()

class FakeSharePlugin extends Object:
	var shared: Array[Dictionary] = []

	func share(data: Dictionary) -> void:
		shared.append(data)

func test_sharing() -> void:
	_check(not ShareSheet.is_available(), "sharing: no share menu without the plugin")
	var plugin := FakeSharePlugin.new()
	Engine.register_singleton(ShareSheet.SINGLETON, plugin)
	var record := _create_record(_random_board())
	_play_randomly(record, 20)
	var board: BoardNode = load("res://frontend/board/board_node.tscn").instantiate()
	add_child(board)
	board.init_with_replay(record.replay()[-1])
	var panel: ReplayPanel = load("res://frontend/replay/replay_panel.tscn").instantiate()
	add_child(panel)
	panel.open_after_fight(board, record)
	var piece_count := get_tree().get_nodes_in_group("piece_nodes").size()

	# Nothing is drawn with --headless, so there is no picture to make
	if DisplayServer.get_name() != "headless":
		await panel._on_share_button_pressed()
		var data := plugin.shared[0]
		var image := Image.load_from_file(data["file_path"])
		_check(image != null and image.get_size() == Vector2i(1080, 1080) and data["mime_type"] == "image/png", "sharing: sends a picture")
		_check(GameRecord.from_code(data["content"]).to_code() == record.to_code(), "sharing: sends the replay")
		_check(get_tree().get_nodes_in_group("piece_nodes").size() == piece_count, "sharing: leaves the board alone")
	ShareSheet.open("Title", "Text", "")
	_check(plugin.shared[-1]["mime_type"] == "text/plain" and not plugin.shared[-1].has("file_path"), "sharing: only text without a picture")
	Engine.unregister_singleton(ShareSheet.SINGLETON)
	panel.free()
	board.free()
	plugin.free()

func test_deleting() -> void:
	var record := _create_record(_random_board())
	_play_randomly(record, 5)
	record.conceded = true
	ReplayLibrary.save(record, false)
	var viewer: ReplayViewer = load("res://frontend/replay/replay_viewer.tscn").instantiate()
	add_child(viewer)
	var panel: ReplayPanel = viewer.get_node("ReplayPanel")
	# Closing the viewer would replace the test scene
	panel.closed.disconnect(viewer._close)
	viewer.open(ReplayLibrary.find(record), record.replay())
	panel._delete_button.pressed.emit()
	_check(panel._delete_modal.visible and ReplayLibrary.has(record), "deleting: asks first")
	var escape := InputEventAction.new()
	escape.action = "open_settings"
	escape.pressed = true
	panel._unhandled_input(escape)
	_check(not panel._delete_modal.visible and ReplayLibrary.has(record), "deleting: can be cancelled")
	panel._delete_button.pressed.emit()
	panel.get_node("%DeleteModal/Rect/V/ConfirmButton").pressed.emit()
	_check(not ReplayLibrary.has(record), "deleting: deletes once confirmed")
	viewer.free()
