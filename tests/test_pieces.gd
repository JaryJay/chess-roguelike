class_name TestPieces extends Node

## Movement tests for the berolina and berserker. When run with the user arg
## --quit-after-tests the scene quits afterwards; otherwise it stays open so
## the output can be read.

var _grid_helper := TestAI.new()
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()

	test_berolina_first_move()
	test_berolina_captures_only_forward()
	test_berolina_after_moving()
	test_berolina_enemy_faces_down()
	test_berolina_gives_check_forward_only()
	test_berolina_promotion()
	test_berolina_double_step_sets_moved()
	test_berserker_player()
	test_berserker_enemy()
	test_berserker_attacks()
	test_symmetric_pieces_unchanged()
	test_new_upgrades()

	print("TestPieces: %d passed, %d failed" % [_passed, _failed])
	_grid_helper.free()
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _board(grid: String) -> Board:
	return _grid_helper.create_board_from_grid(grid)

func _dests(moves: Array[Move]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for m in moves:
		if not result.has(m.to):
			result.append(m.to)
	result.sort()
	return result

func _same(a: Array[Vector2i], b: Array) -> bool:
	var sb: Array[Vector2i] = []
	for v in b:
		sb.append(v)
	sb.sort()
	return a == sb

func test_berolina_first_move() -> void:
	var b := _board("""
k.......
........
........
........
........
........
...O....
.......K""")
	var d := _dests(b.get_available_moves_from(Vector2i(3, 6)))
	_check(_same(d, [Vector2i(2, 5), Vector2i(4, 5), Vector2i(1, 4), Vector2i(5, 4)]),
		"berolina: unmoved moves 1 or 2 diagonally forward, not straight", str(d))

func test_berolina_captures_only_forward() -> void:
	var b := _board("""
k.......
........
........
........
........
..pp....
...O....
.......K""")
	var moves := b.get_available_moves_from(Vector2i(3, 6))
	var d := _dests(moves)
	_check(_same(d, [Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 4)]),
		"berolina: captures straight ahead, diagonal piece blocks instead of being captured", str(d))
	for m in moves:
		if m.to == Vector2i(3, 5):
			_check(m.is_capture(), "berolina: straight-forward move is flagged as a capture")

func test_berolina_after_moving() -> void:
	var b := _board("""
k.......
........
........
........
........
........
...O....
.......K""")
	b.piece_map.get_piece(Vector2i(3, 6)).info = Piece.MOVED
	var d := _dests(b.get_available_moves_from(Vector2i(3, 6)))
	_check(_same(d, [Vector2i(2, 5), Vector2i(4, 5)]), "berolina: only 1 square once moved", str(d))

func test_berolina_enemy_faces_down() -> void:
	var b := _board("""
.......k
...o....
........
........
........
........
........
K.......""")
	b.team_to_move = Team.ENEMY_AI
	var d := _dests(b.get_available_moves_from(Vector2i(3, 1)))
	_check(_same(d, [Vector2i(2, 2), Vector2i(4, 2), Vector2i(1, 3), Vector2i(5, 3)]),
		"berolina: enemy's forward is down the board", str(d))

func test_berolina_gives_check_forward_only() -> void:
	var b := _board("""
........
........
........
........
........
...k....
...O....
.......K""")
	_check(b.is_team_in_check(Team.ENEMY_AI), "berolina: checks a king directly in front")
	var b2 := _board("""
........
........
........
........
........
..k.....
...O....
.......K""")
	_check(not b2.is_team_in_check(Team.ENEMY_AI), "berolina: does not check diagonally")

func test_berolina_promotion() -> void:
	var b := _board("""
.......k
........
..O.....
........
........
........
........
K.......""")
	b.piece_map.get_piece(Vector2i(2, 2)).info = Piece.MOVED
	b = b.perform_move(Move.new(Vector2i(2, 2), Vector2i(1, 1)))
	b.team_to_move = Team.PLAYER
	var moves := b.get_available_moves_from(Vector2i(1, 1))
	var types: Array = []
	var all_promo := true
	for m in moves:
		all_promo = all_promo and m.is_promotion()
		if m.is_promotion() and not types.has(m.promo_info):
			types.append(m.promo_info)
	types.sort()
	var expected: Array = Piece.PROMOTION_TYPES.duplicate()
	expected.sort()
	_check(moves.size() == 8 and all_promo, "berolina: 2 promotion squares x 4 types", "got %d moves" % moves.size())
	_check(types == expected, "berolina: promotes to queen/rook/bishop/knight only", str(types))
	_check(not Piece.PROMOTION_TYPES.has(Piece.Type.BEROLINA) and not Piece.PROMOTION_TYPES.has(Piece.Type.BERSERKER),
		"nothing promotes to berolina or berserker")
	var after := b.perform_move(Move.new(Vector2i(1, 1), Vector2i(0, 0), 0, Piece.Type.QUEEN))
	_check(after.piece_map.get_piece(Vector2i(0, 0)).type == Piece.Type.QUEEN, "berolina: promotion produces the chosen piece")

func test_berolina_double_step_sets_moved() -> void:
	var b := _board("""
k.......
........
........
........
........
........
...O....
.......K""")
	b = b.perform_move(Move.new(Vector2i(3, 6), Vector2i(1, 4)))
	var p := b.piece_map.get_piece(Vector2i(1, 4))
	_check(p.info & Piece.MOVED != 0, "berolina: MOVED flag set after moving")
	b.team_to_move = Team.PLAYER
	var d := _dests(b.get_available_moves_from(Vector2i(1, 4)))
	_check(_same(d, [Vector2i(0, 3), Vector2i(2, 3)]), "berolina: no second double step", str(d))

func test_berserker_player() -> void:
	var b := _board("""
k.......
........
........
........
...Z....
........
........
.......K""")
	var d := _dests(b.get_available_moves_from(Vector2i(3, 4)))
	var backwards := d.filter(func(v): return v.y > 4)
	_check(d.size() == 18, "berserker: 18 moves from the middle of an empty board", str(d.size()))
	_check(backwards.is_empty(), "berserker: never moves backwards (player)", str(backwards))
	_check(d.has(Vector2i(3, 0)) and d.has(Vector2i(0, 4)) and d.has(Vector2i(7, 4)) and d.has(Vector2i(0, 1)) and d.has(Vector2i(7, 0)),
		"berserker: slides forward, sideways and diagonally forward")

func test_berserker_enemy() -> void:
	var b := _board("""
.......k
........
........
...z....
........
........
........
K.......""")
	b.team_to_move = Team.ENEMY_AI
	var d := _dests(b.get_available_moves_from(Vector2i(3, 3)))
	var backwards := d.filter(func(v): return v.y < 3)
	_check(d.size() == 18, "berserker: enemy has 18 moves too", str(d.size()))
	_check(backwards.is_empty(), "berserker: enemy's forward is down the board", str(backwards))

func test_berserker_attacks() -> void:
	var b := _board("""
...k....
........
........
........
...Z....
........
........
.......K""")
	_check(b.is_team_in_check(Team.ENEMY_AI), "berserker: checks along its forward file")
	var b2 := _board("""
.......K
........
........
........
...Z....
........
........
...k....""")
	_check(not b2.is_team_in_check(Team.ENEMY_AI), "berserker: does not attack backwards")

func test_symmetric_pieces_unchanged() -> void:
	# Team-relative directions must not change pieces whose moves are symmetric
	for type: Piece.Type in [Piece.Type.QUEEN, Piece.Type.ROOK, Piece.Type.BISHOP, Piece.Type.KNIGHT, Piece.Type.KING]:
		var rule := PieceRules.get_rule(type)
		var p_dirs: Array = rule.player_moves.map(func(m): return m.dir)
		var e_dirs: Array = rule.enemy_moves.map(func(m): return m.dir)
		p_dirs.sort()
		e_dirs.sort()
		_check(p_dirs == e_dirs, "%s: same move set for both teams" % Piece.type_to_string(type))

func _count(types: Array[Piece.Type], t: Piece.Type) -> int:
	return types.count(t)

func _find_upgrade(display_name: String) -> Upgrade:
	for u in Upgrades.upgrades:
		if u.display_name == display_name:
			return u
	return null

func test_new_upgrades() -> void:
	Upgrades.load_upgrades()
	var P := Piece.Type.PAWN
	var BO := Piece.Type.BEROLINA
	var BZ := Piece.Type.BERSERKER
	var army: Array[Piece.Type] = [Piece.Type.QUEEN, Piece.Type.ROOK, Piece.Type.KNIGHT, P, P]

	# Deterministic upgrades: name -> [expected berolinas, expected berserkers, expected pawns]
	var cases := {
		"Sidestep training": [2, 0, 1],
		"Foreign exchange": [1, 0, 2],
		"Bloodlust": [0, 1, 2],
		"No turning back": [0, 1, 2],
	}
	for upgrade_name: String in cases:
		var u := _find_upgrade(upgrade_name)
		_check(u != null, "upgrade '%s' loads" % upgrade_name)
		if u == null: continue
		var setup := GameSetup.new()
		setup.piece_types = army.duplicate()
		_check(u.is_applicable(setup), "upgrade '%s' applies to a monarchy army" % upgrade_name)
		u.apply(setup)
		var got := [_count(setup.piece_types, BO), _count(setup.piece_types, BZ), _count(setup.piece_types, P)]
		_check(got == cases[upgrade_name], "upgrade '%s' result" % upgrade_name, str(got))

	# Gambles: check every outcome is one of the allowed ones
	for i in 20:
		var setup := GameSetup.new()
		setup.piece_types = army.duplicate()
		_find_upgrade("Pawn reform").apply(setup)
		var n := _count(setup.piece_types, BO)
		if not (n in [2, 3] and _count(setup.piece_types, P) == 0):
			_check(false, "upgrade 'Pawn reform' outcome", str(setup.piece_types))
			return
		setup = GameSetup.new()
		setup.piece_types = army.duplicate()
		_find_upgrade("Unleash the beast").apply(setup)
		if not (_count(setup.piece_types, Piece.Type.KNIGHT) == 0 and _count(setup.piece_types, BZ) in [0, 1]):
			_check(false, "upgrade 'Unleash the beast' outcome", str(setup.piece_types))
			return
	_check(true, "gamble upgrades only produce allowed outcomes (20 trials each)")

	# Upgrades that need a missing piece must not be offered
	var no_rook := GameSetup.new()
	no_rook.piece_types = [P, P] as Array[Piece.Type]
	_check(not _find_upgrade("Bloodlust").is_applicable(no_rook), "'Bloodlust' not offered without a rook")
