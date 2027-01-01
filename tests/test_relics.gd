class_name TestRelics extends Node

## Checks each relic's rules, then plays through the game scene with them.
## When run with the user arg --quit-after-tests the scene quits afterwards

const R := RuleSet.Relics
const SPAWN_TIME := 2.5

var _grid_helper := TestAI.new()
var _game: Game
var _passed := 0
var _failed := 0

func _ready() -> void:
	seed(1)
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	RelicLibrary.load_relics()
	Bosses.load_bosses()
	RunSave.path = "user://test_relics.save"
	Settings.has_inspected_piece = true
	# Collects events without sending any
	Telemetry.url = "http://127.0.0.1:1"
	Telemetry.queue_path = "user://test_relics_telemetry.json"
	Telemetry._queue.clear()
	Settings.share_data = true
	Settings.asked_to_share_data = true

	test_library()
	test_crozier()
	test_boots()
	test_mask()
	test_mask_repetition()
	test_en_passant_needs_a_double_step()
	test_couch()
	test_wreath()
	test_pick()
	test_couch_rewards()
	test_useless_rewards()
	test_patterns()
	test_jesters()
	test_random_games()
	test_saved_offers()
	await test_boss_offers_relic_then_upgrades()
	await test_pocket_watch()
	await test_pocket_watch_after_promotion()
	await test_pocket_watch_after_jester()
	await test_stalemate_win()

	_game.queue_free()
	_grid_helper.free()
	Telemetry._queue.clear()
	Telemetry._save_queue()
	RunSave.delete()
	print("TestRelics: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _board(grid: String, relics: int = 0, to_move: Team = Team.PLAYER) -> Board:
	var b := _grid_helper.create_board_from_grid(grid)
	b.rules = RuleSet.new(relics)
	b.team_to_move = to_move
	return b

func _targets(b: Board, from: Vector2i) -> Array:
	var targets := b.get_available_moves_from(from).map(func(m: Move): return m.to)
	targets.sort()
	return targets

func _move(b: Board, from: Vector2i, to: Vector2i) -> Board:
	for move in b.get_available_moves_from(from):
		if move.to == to:
			return b.perform_move(move)
	_check(false, "move %s -> %s is available" % [from, to])
	return b

func test_library() -> void:
	_check(RelicLibrary.relics.size() == R.size(), "library: every relic is described")
	var flags := 0
	for relic in RelicLibrary.relics:
		flags |= relic.flag
		_check(ResourceLoader.exists("res://frontend/relics/textures/%s.tres" % relic.id), "library: %s has art" % relic.id)
	_check(flags == RuleSet.ALL_RELICS, "library: no relic shares a flag")

func test_crozier() -> void:
	const GRID := """
.k......
........
...p....
...B....
........
.......K"""
	_check(not _targets(_board(GRID), Vector2i(3, 3)).has(Vector2i(3, 2)), "crozier: bishops can't step sideways without it")
	var targets := _targets(_board(GRID, R.CROZIER), Vector2i(3, 3))
	for to: Vector2i in [Vector2i(3, 2), Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 4)]:
		_check(targets.has(to), "crozier: steps to %s" % to)
	_check(not targets.has(Vector2i(5, 3)), "crozier: only one square")

	const CHECK := """
...bK...
........
k......."""
	_check(not _board(CHECK, R.CROZIER).is_team_in_check(Team.PLAYER), "crozier: not for enemy bishops")
	const BARE := """
k...
....
..BK"""
	_check(_board(BARE).get_match_result() == Match.Result.DRAW_INSUFFICIENT_MATERIAL, "crozier: a bare bishop draws without it")
	_check(_board(BARE, R.CROZIER).get_match_result() == Match.Result.IN_PROGRESS, "crozier: a bare bishop plays on")

const PAWN_GRID := """
k.......
........
........
........
...P.O..
........
.......K"""

func _moved_pawns(relics: int) -> Board:
	var b := _board(PAWN_GRID, relics)
	for x in [3, 5]:
		b.piece_map.get_piece(Vector2i(x, 4)).info = Piece.MOVED
	return b

func test_boots() -> void:
	_check(_targets(_moved_pawns(0), Vector2i(3, 4)) == [Vector2i(3, 3)], "boots: one step without them")
	_check(_targets(_moved_pawns(R.SEVEN_LEAGUE_BOOTS), Vector2i(3, 4)) == [Vector2i(3, 2), Vector2i(3, 3)], "boots: pawns always step twice")
	_check(_targets(_moved_pawns(R.SEVEN_LEAGUE_BOOTS), Vector2i(5, 4)).has(Vector2i(7, 2)), "boots: so do berolinas")
	var b := _board("""
k.......
........
...p....
........
........
.......K""", R.SEVEN_LEAGUE_BOOTS, Team.ENEMY_AI)
	b.piece_map.get_piece(Vector2i(3, 2)).info = Piece.MOVED
	_check(_targets(b, Vector2i(3, 2)) == [Vector2i(3, 3)], "boots: not for enemy pawns")

func test_mask() -> void:
	_check(_targets(_moved_pawns(R.JANUS_MASK), Vector2i(3, 4)) == [Vector2i(3, 3), Vector2i(3, 5)], "mask: pawns step back")
	var berolina := _targets(_moved_pawns(R.JANUS_MASK), Vector2i(5, 4))
	_check(berolina.has(Vector2i(4, 5)) and berolina.has(Vector2i(6, 5)), "mask: berolinas step back diagonally")
	var b := _board("""
k.......
........
...P....
...r....
........
.......K""", R.JANUS_MASK)
	_check(not _targets(b, Vector2i(3, 2)).has(Vector2i(3, 3)), "mask: can't capture backwards")

func test_mask_repetition() -> void:
	var b := _moved_pawns(R.JANUS_MASK)
	for i in 4:
		if b.is_match_over():
			break
		b = _move(b, Vector2i(3, 4), Vector2i(3, 5))
		b = _move(b, Vector2i(0, 0), Vector2i(1, 0))
		b = _move(b, Vector2i(3, 5), Vector2i(3, 4))
		b = _move(b, Vector2i(1, 0), Vector2i(0, 0))
	_check(b.get_match_result() == Match.Result.DRAW_THREEFOLD_REPETITION, "mask: shuffling a pawn is a repetition")

func test_en_passant_needs_a_double_step() -> void:
	var b := _board("""
k.......
........
...P....
..p.....
........
...P....
.......K""", R.JANUS_MASK)
	b = _move(b, Vector2i(3, 2), Vector2i(3, 3))
	_check(not _targets(b, Vector2i(2, 3)).has(Vector2i(3, 4)), "en passant: not when a pawn steps back beside another")
	b = _board("""
k.......
........
........
..p.....
........
...P....
.......K""", R.SEVEN_LEAGUE_BOOTS)
	b.piece_map.get_piece(Vector2i(3, 5)).info = Piece.MOVED
	b = _move(b, Vector2i(3, 5), Vector2i(3, 3))
	_check(_targets(b, Vector2i(2, 3)).has(Vector2i(3, 4)), "en passant: works on every double step")

func test_couch() -> void:
	const GRID := """
.....k..
..z.....
........
........
....Z...
.......K"""
	_check(not _targets(_board(GRID), Vector2i(4, 4)).has(Vector2i(4, 5)), "couch: berserkers can't go back without it")
	_check(_targets(_board(GRID, R.THERAPY_COUCH), Vector2i(4, 4)).has(Vector2i(4, 5)), "couch: yours go back")
	_check(_targets(_board(GRID, R.THERAPY_COUCH, Team.ENEMY_AI), Vector2i(2, 1)).has(Vector2i(2, 0)), "couch: so do the enemy's")

func test_wreath() -> void:
	const ENEMY_STUCK := """
k.......
..Q.....
........
.......K"""
	const PLAYER_STUCK := """
K.......
..q.....
........
.......k"""
	_check(_board(ENEMY_STUCK, 0, Team.ENEMY_AI).get_match_result() == Match.Result.DRAW_STALEMATE, "wreath: a draw without it")
	_check(_board(ENEMY_STUCK, R.LAUREL_WREATH, Team.ENEMY_AI).get_match_result() == Match.Result.WIN, "wreath: trapping the enemy wins")
	_check(_board(PLAYER_STUCK, R.LAUREL_WREATH).get_match_result() == Match.Result.WIN, "wreath: being trapped wins")

func _setup(types: Array[Piece.Type], boss: int, relics: int = 0) -> GameSetup:
	var setup := GameSetup.new()
	setup.difficulty = Config.difficulties[0]
	setup.faction = Config.factions[0]
	setup.piece_types = types
	setup.is_boss_fight = boss >= 0
	setup.boss_index = boss
	setup.relics = relics
	return setup

func test_pick() -> void:
	var clover_after := [false, false]
	var ok := true
	var always_suits_any := true
	for i in 300:
		for boss in 2:
			var setup := _setup([Piece.Type.BISHOP, Piece.Type.PAWN], boss, R.POCKET_WATCH)
			var picked := RelicLibrary.pick(setup, 3)
			ok = ok and picked.size() == 3 and picked.all(func(r: Relic): return r.flag != R.POCKET_WATCH)
			always_suits_any = always_suits_any and picked.any(func(r: Relic): return r.needs_any.is_empty())
			clover_after[boss] = clover_after[boss] or picked.any(func(r: Relic): return r.flag == R.FOUR_LEAF_CLOVER)
	_check(ok, "pick: three relics, never one you own")
	_check(always_suits_any, "pick: one always suits any army")
	_check(clover_after == [true, false], "pick: the clover only comes after the first boss", str(clover_after))
	var knights := RelicLibrary.pick(_setup([Piece.Type.KNIGHT], 0), 7)
	_check(knights.all(func(r: Relic): return r.needs_any.is_empty()), "pick: nothing an army can't use")

func test_couch_rewards() -> void:
	var army: Array[Piece.Type] = [Piece.Type.QUEEN, Piece.Type.ROOK, Piece.Type.BISHOP, Piece.Type.KNIGHT, Piece.Type.PAWN, Piece.Type.PAWN]
	var counts: Array[int] = []
	for relics: int in [0, R.THERAPY_COUCH]:
		var count := 0
		for i in 500:
			var picked := Rewards.pick(_setup(army, -1, relics), 3)
			_check_quietly(picked.size() == 3 and picked[0] != picked[1] and picked[1] != picked[2] and picked[0] != picked[2], "couch: rewards stay distinct")
			if picked.any(func(r: Reward): return r.can_give(Piece.Type.BERSERKER)):
				count += 1
		counts.append(count)
	_check(counts[1] > counts[0] * 1.3, "couch: berserkers are offered more often", str(counts))

func test_jesters() -> void:
	const GRID := """
....k...
...j....
...P....
........
....K..."""
	var can_pull_back := func(relics: int) -> bool:
		return _board(GRID, relics, Team.ENEMY_AI).get_available_moves().any(
			func(m: Move): return m.is_puppet() and m.to == Vector2i(3, 3))
	_check(can_pull_back.call(R.JANUS_MASK) and not can_pull_back.call(0), "mask: jesters can move pawns back too")

func test_useless_rewards() -> void:
	var army: Array[Piece.Type] = [Piece.Type.BERSERKER, Piece.Type.PAWN]
	var is_offered := func(relics: int) -> bool:
		return Rewards.pick(_setup(army, -1, relics), 100).any(func(r: Reward): return r.display_name == "Let me go back!")
	_check(is_offered.call(0) and not is_offered.call(R.THERAPY_COUCH), "couch: never offers a berserker for a queen")

func _check_quietly(cond: bool, label: String) -> void:
	if not cond:
		_check(false, label)

func test_patterns() -> void:
	var all := RuleSet.new(RuleSet.ALL_RELICS)
	_check(MoveDiagram.get_pattern(Piece.Type.BERSERKER, Team.PLAYER, all).unbounded_dirs.size() == 8, "inspecting: shows the couch")
	_check(MoveDiagram.get_pattern(Piece.Type.BERSERKER).unbounded_dirs.size() == 5, "inspecting: not without it")
	var pawn := MoveDiagram.get_pattern(Piece.Type.PAWN, Team.PLAYER, all)
	_check(pawn.squares.get(Vector2i(0, -2)) == MovePattern.MOVE and pawn.squares.get(Vector2i(0, 1)) == MovePattern.MOVE, "inspecting: shows the boots and the mask", str(pawn.squares))

## Saves, replay codes, and attack detection must all agree on the rules
func test_random_games() -> void:
	var army: Array[Piece.Type] = [Piece.Type.BISHOP, Piece.Type.BISHOP, Piece.Type.BERSERKER, Piece.Type.PAWN, Piece.Type.PAWN, Piece.Type.BEROLINA, Piece.Type.BEROLINA]
	for i in 12:
		var enemies := PiecesGenerator.generate_piece_types(1800)
		var empty := TilesGenerator.generate_board(army.size() + enemies.size() + 2)
		empty.rules = RuleSet.new(RuleSet.ALL_RELICS)
		var b := PiecesGenerator.populate_board(empty, army, enemies)
		var record := GameRecord.create(_setup(army, -1, RuleSet.ALL_RELICS), 6, b)
		var agrees := true
		for turn in 120:
			if b.is_match_over():
				break
			for move in b.get_available_captures():
				agrees = agrees and (move.is_en_passant() or b.is_square_under_attack(move.to, b.team_to_move))
			var move: Move = b.get_available_moves().pick_random()
			record.moves.append(move)
			b = b.perform_move(move)
		record.result = b.get_match_result()
		var loaded := GameRecord.from_code(record.to_code())
		var boards := loaded.replay() if loaded else ([] as Array[Board])
		_check(agrees and not boards.is_empty() and boards[-1].hash() == b.hash(), "random game %d: replays with every relic" % i)

		var save := RunSave.new()
		save.game_setup = _setup(army, -1, RuleSet.ALL_RELICS)
		save.fight_number = 6
		save.stats = RunStats.new()
		save.board = b
		save.record = record
		save.used_pocket_watch = true
		save.write()
		var read := RunSave.read()
		_check(read.used_pocket_watch and read.game_setup.relics == RuleSet.ALL_RELICS and str(read.board.get_available_moves()) == str(b.get_available_moves()),
			"random game %d: same moves after saving" % i)
	var plain := GameRecord.create(_setup(army, -1), 1, _board(PAWN_GRID))
	_check(Marshalls.base64_to_raw(plain.to_code().trim_prefix(GameRecord.CODE_PREFIX).left(4))[0] == 1, "codes: unchanged without relics")
	plain.start.rules = RuleSet.new(1 << 31)
	_check(plain._to_bytes().decode_u32(1) == 1 << 31, "codes: room for 32 relics")
	_check(GameRecord.from_code(plain.to_code()) == null, "codes: unknown relics are refused")

func test_saved_offers() -> void:
	var save := RunSave.new()
	save.game_setup = _setup([Piece.Type.BISHOP], 0)
	save.fight_number = 6
	save.stats = RunStats.new()
	save.rewards = RelicLibrary.pick(save.game_setup, 3)
	save.write()
	_check(RunSave.read().rewards == save.rewards, "saves: keep the relics on offer")

#region in the game

func _open_game(b: Board, fight: int, relics: int) -> void:
	if _game:
		_game.queue_free()
		await _wait(0.1)
		GameCamera._instance = null
	var save := RunSave.new()
	save.game_setup = _setup([Piece.Type.QUEEN, Piece.Type.PAWN], -1, relics)
	save.game_setup.enemy_credits = 500
	save.fight_number = fight
	save.stats = RunStats.new()
	save.player_is_white = true
	save.board = b
	_game = load("res://frontend/game.tscn").instantiate()
	add_child(_game)
	_game.init_with_save(save)
	_game.board.ai_thread2.move_found.disconnect(_game.board._on_ai_thread_move_found)
	await _wait(SPAWN_TIME + (2.0 if fight % 5 == 0 else 0.0))

func _player_plays(from: Vector2i, to: Vector2i, promotion := Piece.Type.UNSET) -> void:
	var board := _game.board
	board._select_piece_node(board.piece_nodes.get_piece_node_by_pos(from))
	var target: PieceNode = board.piece_nodes.get_piece_node_by_pos(to) if board.b.piece_map.has_piece(to) else null
	_check(board._attempt_move_to(to, target), "played %s to %s" % [from, to])
	if promotion != Piece.Type.UNSET:
		board._on_promotion_ui_promotion_chosen(promotion)

func _enemy_plays(from: Vector2i, to: Vector2i) -> void:
	for move in _game.board.b.get_available_moves_from(from):
		if move.to == to:
			_game.board._on_ai_thread_move_found(move)
			return
	_check(false, "the enemy can play %s to %s" % [from, to])

func _nodes_match_board() -> bool:
	var board := _game.board
	var nodes := board.piece_nodes.get_all_piece_nodes().filter(func(n: PieceNode): return not n.is_queued_for_deletion())
	return nodes.size() == board.b.piece_map.get_all_pieces().size() and nodes.all(func(n: PieceNode):
		return board.b.piece_map.has_piece(n.piece().pos) and board.b.piece_map.get_piece(n.piece().pos).equals(n.piece()))

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func test_boss_offers_relic_then_upgrades() -> void:
	await _open_game(_board("""
....k...
.R......
........
........
R.......
....K..."""), 5, 0)
	_player_plays(Vector2i(0, 4), Vector2i(0, 0))
	await _wait(6.0)
	_check(_game.replay_panel.visible, "boss: the fight can be reviewed first")
	_game._on_replay_panel_closed()
	await _wait(1.0)
	var ui := _game.reward_select_ui
	_check(ui.visible and _game._offered_rewards.size() == 3 and _game._offered_rewards.all(func(r: Reward): return r is Relic), "boss: offers three relics")
	_check(RunSave.read().rewards == _game._offered_rewards, "boss: the offer is saved")

	var clover := RelicLibrary.from_flags(R.FOUR_LEAF_CLOVER)[0]
	var offer: Array[Reward] = [clover]
	ui.open(_game.game_setup, offer)
	await _wait(1.0)
	ui._on_card_chosen(ui._card_nodes[0])
	await _wait(0.4)
	var saved := RunSave.read()
	_check(saved.game_setup.relics == R.FOUR_LEAF_CLOVER and saved.rewards.size() == 4 and saved.rewards.all(func(r: Reward): return r is ArmyReward),
		"boss: closing the game here still leaves the upgrades to choose")
	var event: Dictionary = Telemetry._queue.filter(func(e: Dictionary): return e.name == "reward_chosen").back()
	_check(event.data.chosen == "Four-Leaf Clover" and event.data.offered.size() == 3, "telemetry: records the relics offered and chosen", str(event))
	await _wait(3.0)
	_check(ui.visible and ui._card_nodes.size() == 4, "clover: four upgrades right after it")
	ui._on_card_chosen(ui._card_nodes[0])
	await _wait(5.0)
	_check(not ui.visible and _game.fight_number == 6 and _game.board.b.rules.relics == R.FOUR_LEAF_CLOVER, "boss: then the next fight starts")
	_check(_game.relic_bar._buttons.size() == 1, "boss: the relic shows in the next fight")

func test_pocket_watch() -> void:
	await _open_game(_board("""
....k...
...r....
........
...R....
....P...
....K..."""), 6, R.POCKET_WATCH)
	var start := _game.board.b
	_check(not _game._can_take_back(), "watch: nothing to take back yet")
	_player_plays(Vector2i(3, 3), Vector2i(3, 1))
	_check(not _game._can_take_back(), "watch: not during the enemy's turn")
	_enemy_plays(Vector2i(4, 0), Vector2i(3, 1))
	_check(_game.stats.captured == 1 and _game.stats.lost == 1 and _game.stats.moves == 1, "watch: a trade is counted")
	_check(_game._can_take_back() and not _game.relic_popup._take_back_button.disabled, "watch: ready after the reply")
	_game._on_relic_popup_take_back_pressed()
	_check(_game.board.b.hash() == start.hash(), "watch: goes back to the same position")
	_check(_game.stats.captured == 0 and _game.stats.lost == 0 and _game.stats.moves == 0, "watch: the trade no longer counts")
	_check(_game._record.moves.is_empty(), "watch: the replay leaves out what was taken back")
	await _wait(0.6)
	_check(_nodes_match_board(), "watch: the pieces are back")
	_check(not _game._can_take_back() and RunSave.read().used_pocket_watch, "watch: only once, even after saving")
	_player_plays(Vector2i(4, 4), Vector2i(4, 2))
	_enemy_plays(Vector2i(4, 0), Vector2i(5, 0))
	_check(not _game._can_take_back(), "watch: still used up later")
	_check(not _game._record.replay().is_empty(), "watch: the fight can still be replayed")

func test_pocket_watch_after_promotion() -> void:
	await _open_game(_board("""
.......k
P.......
........
......p.
........
....K..."""), 6, R.POCKET_WATCH)
	_player_plays(Vector2i(0, 1), Vector2i(0, 0), Piece.Type.QUEEN)
	_check(_game.stats.promotions == 1, "watch: a promotion is counted")
	_enemy_plays(Vector2i(7, 0), Vector2i(7, 1))
	_game._on_relic_popup_take_back_pressed()
	await _wait(0.6)
	_check(_game.stats.promotions == 0 and _nodes_match_board(), "watch: undoes a promotion")
	_player_plays(Vector2i(0, 1), Vector2i(0, 0), Piece.Type.ROOK)
	_check(_game.board.b.piece_map.get_piece(Vector2i(0, 0)).type == Piece.Type.ROOK, "watch: play goes on afterwards")

func test_pocket_watch_after_jester() -> void:
	await _open_game(_board("""
....k...
........
...j....
...R....
....K..."""), 6, R.POCKET_WATCH)
	var start := _game.board.b
	_player_plays(Vector2i(4, 4), Vector2i(5, 4))
	for move in _game.board.b.get_available_moves():
		if move.is_puppet() and move.from == Vector2i(3, 3) and move.to == Vector2i(0, 3):
			_game.board._on_ai_thread_move_found(move)
			break
	_check(_game.board.b.piece_map.has_piece(Vector2i(0, 3)) and _game.board.b.piece_map.get_piece(Vector2i(0, 3)).is_distracted(), "watch: a jester moves the player's rook")
	_game._on_relic_popup_take_back_pressed()
	await _wait(0.6)
	_check(_game.board.b.hash() == start.hash() and _nodes_match_board(), "watch: undoes a jester's trick")
	_check(not _game.board.b.piece_map.get_piece(Vector2i(3, 3)).is_distracted(), "watch: the rook isn't distracted anymore")

func test_stalemate_win() -> void:
	for fight: int in [6, 5]:
		await _open_game(_board("""
k.......
........
...Q....
.......K
P.......""", R.LAUREL_WREATH), fight, R.LAUREL_WREATH)
		_player_plays(Vector2i(3, 2), Vector2i(2, 1))
		_check(_game.saved_game_result == Match.Result.WIN and _game.stats.fights_won == 1, "wreath: fight %d is won" % fight)
		await _wait(6.0 if fight == 5 else 2.0)
		_check(_game.replay_panel.visible and _game.replay_panel._boards.size() == 2, "wreath: fight %d can be reviewed" % fight)
		_game._on_replay_panel_closed()
		await _wait(0.5)
		_check(_game.reward_select_ui.visible, "wreath: fight %d gives a reward" % fight)

#endregion
