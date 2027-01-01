class_name TestPieces extends Node

## Movement tests for the berolina and berserker. When run with the user arg
## --quit-after-tests the scene quits afterwards; otherwise it stays open so
## the output can be read.

var _grid_helper := TestAI.new()
var _passed := 0
var _failed := 0
var _error_counter := ErrorCounter.new()

func _ready() -> void:
	OS.add_logger(_error_counter)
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
	test_jester_moves()
	test_jester_diagram()
	test_jester_puppets()
	test_jester_puppet_limits()
	test_jester_check()
	test_jester_escapes_check()
	test_jester_distracts()
	test_jester_draw()
	test_symmetric_pieces_unchanged()
	test_new_upgrades()
	test_reward_outcomes()
	test_reward_pick()
	test_jesters_are_rare()
	test_move_patterns()
	test_promotion_zone()
	test_board_generation()
	test_board_shapes()
	test_can_promote_first_move()
	test_pieces_not_boxed_in()
	test_armies_never_overlap()
	test_sides()
	test_first_move_checkmate()
	test_check_threats()

	OS.remove_logger(_error_counter)
	_check(_error_counter.errors.is_empty(), "no errors were raised", str(_error_counter.errors))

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

func _find_upgrade(display_name: String) -> Reward:
	for u in Rewards.rewards:
		if u.display_name == display_name:
			return u
	return null

func _puppet_dests(b: Board, jester: Vector2i, puppet: Vector2i) -> Array[Vector2i]:
	return _dests(b.get_available_moves_from(jester).filter(func(m: Move): return m.is_puppet() and m.from == puppet))

func test_jester_moves() -> void:
	var b := _board("""
k.......
........
........
...p....
...J....
........
........
.......K""")
	var moves := b.get_available_moves_from(Vector2i(3, 4))
	var own := moves.filter(func(m: Move): return not m.is_puppet())
	_check(own.size() == 7 and not own.any(func(m: Move): return m.is_capture()), "jester: moves like a king, but can't capture", str(own))
	_check(_puppet_dests(b, Vector2i(3, 4), Vector2i(3, 3)).is_empty(), "jester: can't move a blocked pawn")
	var pattern := MovePattern.compute(Piece.Type.JESTER)
	_check(pattern.squares.size() == 8 and pattern.squares.values().all(func(f): return f == MovePattern.MOVE) and pattern.puppets,
		"jester diagram: 8 move-only squares", str(pattern.squares))

func test_jester_diagram() -> void:
	for team: Team in [Team.PLAYER, Team.ENEMY_AI]:
		var pattern := MovePattern.compute(Piece.Type.JESTER, team)
		_check(pattern.puppet_squares.size() == 6 and not pattern.puppet_squares.any(func(s): return pattern.squares.has(s)),
			"jester diagram: the example enemy's squares don't overlap its own (%s)" % team, str(pattern.puppet_squares))

func test_jester_puppets() -> void:
	for team: Team in [Team.PLAYER, Team.ENEMY_AI]:
		var b := _board("""
k.......
........
..n.....
...J....
........
........
........
.......K""" if team.is_player() else """
k.......
........
..N.....
...j....
........
........
........
.......K""")
		b.team_to_move = team
		var d := _puppet_dests(b, Vector2i(3, 3), Vector2i(2, 2))
		_check(d.size() == 8, "jester: moves a neighboring knight (%s)" % team, str(d))
		var legal := b.get_available_moves().filter(func(m: Move): return m.is_puppet())
		var after := b.perform_move(legal[0])
		_check(after.team_to_move == team.opponent() and after.piece_map.get_piece(legal[0].to).team == team.opponent()
			and after.piece_map.has_piece(Vector2i(3, 3)), "jester: puppeting uses the turn and keeps the piece's team (%s)" % team)

func test_jester_puppet_limits() -> void:
	var b := _board("""
.......k
........
.R......
.r.P....
..J.....
........
.q......
.......K""")
	var d := _puppet_dests(b, Vector2i(2, 4), Vector2i(1, 3))
	_check(_same(d, [Vector2i(0, 3), Vector2i(2, 3), Vector2i(1, 4), Vector2i(1, 5)]), "jester: puppets don't capture", str(d))
	_check(_puppet_dests(b, Vector2i(2, 4), Vector2i(1, 6)).is_empty(), "jester: can't reach two squares away")

	b = _board("""
........
........
........
........
........
.....k..
.pJ.....
K.......""")
	b.piece_map.get_piece(Vector2i(1, 6)).info = Piece.MOVED
	_check(_puppet_dests(b, Vector2i(2, 6), Vector2i(1, 6)).is_empty(), "jester: puppets don't promote")
	b = _board("""
........
........
........
..k.....
..J.....
........
........
K.......""")
	b.team_to_move = Team.PLAYER
	_check(_puppet_dests(b, Vector2i(2, 4), Vector2i(2, 3)).is_empty(), "jester: can't move a king")

	# Puppeting must not open a line to your own king
	b = _board("""
r......k
........
........
........
........
n.......
.J......
K.......""")
	_check(_puppet_dests(b, Vector2i(1, 6), Vector2i(0, 5)).is_empty(), "jester: can't expose its own king")

func test_jester_check() -> void:
	var b := _board("""
...k....
...b....
..J.....
........
........
........
........
...R...K""")
	var moves := b.get_available_moves_from(Vector2i(2, 2)).filter(func(m: Move): return m.is_puppet())
	_check(moves.size() > 0 and moves.all(func(m: Move): return m.is_check()), "jester: moving a pinned piece gives check", str(moves))
	_check(b.perform_move(moves[0]).is_team_in_check(Team.ENEMY_AI), "jester: the exposed king is in check")

func test_jester_escapes_check() -> void:
	var b := _board("""
.......k
........
........
........
........
........
.....Jq.
.......K""")
	_check(b.is_team_in_check(Team.PLAYER), "jester: the king starts in check")
	var moves := b.get_available_moves_from(Vector2i(5, 6))
	_check(moves.any(func(m: Move): return m.is_puppet()), "jester: can move the attacker away")
	_check(moves.all(func(m: Move): return not b.perform_move(m).is_team_in_check(Team.PLAYER)), "jester: puppet moves must end the check")

func test_jester_distracts() -> void:
	var b := _board("""
.......k
p.......
..n.....
...J....
........
........
P.......
.......K""")
	var puppeted := b.perform_move(Move.new(Vector2i(2, 2), Vector2i(4, 3), Move.PUPPET))
	_check(puppeted.piece_map.get_piece(Vector2i(4, 3)).is_distracted() and puppeted.get_available_moves_from(Vector2i(4, 3)).is_empty(),
		"distracted: a puppeted piece can't move on its next turn")
	_check(puppeted.is_square_under_attack(Vector2i(6, 4), Team.ENEMY_AI), "distracted: it still guards squares")
	var next := puppeted.perform_move(Move.new(Vector2i(0, 1), Vector2i(0, 2)))
	_check(not next.piece_map.get_piece(Vector2i(4, 3)).is_distracted(), "distracted: it wears off after the owner's turn")
	_check(puppeted.piece_map.get_piece(Vector2i(4, 3)).is_distracted(), "distracted: earlier boards aren't changed")
	next = next.perform_move(Move.new(Vector2i(0, 6), Vector2i(0, 5)))
	_check(next.get_available_moves_from(Vector2i(4, 3)).size() == 8, "distracted: it can move again afterwards")

func test_jester_draw() -> void:
	var b := _board("""
k.......
........
....j...
........
...J....
........
........
.......K""")
	_check(b.get_match_result() == Match.Result.DRAW_INSUFFICIENT_MATERIAL, "jester: kings and jesters alone are a draw")

func test_new_upgrades() -> void:
	Rewards.load_rewards()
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

	# Ways out of berolinas and berserkers: name -> the army it leaves
	var special_army: Array[Piece.Type] = [BO, BO, BZ, P]
	var exits := {
		"Back in line": [BO, BZ, P, P, P],
		"Diagonal thinking": [BZ, P, Piece.Type.BISHOP, P],
		"Anger management": [BO, BO, P, Piece.Type.ROOK, Piece.Type.BISHOP],
		"Let me go back!": [BO, BO, Piece.Type.QUEEN],
	}
	for upgrade_name: String in exits:
		var setup := GameSetup.new()
		setup.piece_types = special_army.duplicate()
		var u := _find_upgrade(upgrade_name)
		_check(u.is_applicable(setup), "upgrade '%s' applies" % upgrade_name)
		u.apply(setup)
		_check(setup.piece_types == exits[upgrade_name], "upgrade '%s' result" % upgrade_name, str(setup.piece_types))

	# Gamble: check every outcome is one of the allowed ones
	for i in 20:
		var setup := GameSetup.new()
		setup.piece_types = army.duplicate()
		_find_upgrade("Unleash the beast").apply(setup)
		if not (_count(setup.piece_types, Piece.Type.KNIGHT) == 0 and [_count(setup.piece_types, BZ), _count(setup.piece_types, P)] in [[1, 2], [0, 4]]):
			_check(false, "upgrade 'Unleash the beast' outcome", str(setup.piece_types))
			return
	_check(true, "'Unleash the beast' only produces allowed outcomes (20 trials)")

	# Upgrades that need a missing piece must not be offered
	var no_rook := GameSetup.new()
	no_rook.piece_types = [P, P] as Array[Piece.Type]
	_check(not _find_upgrade("Bloodlust").is_applicable(no_rook), "'Bloodlust' not offered without a rook")

func test_reward_outcomes() -> void:
	# A gamble applies exactly the outcome it is given
	var gamble := _find_upgrade("Pawn lottery") as ArmyReward
	_check(gamble != null and gamble.get_outcome_count() == 2, "'Pawn lottery' has 2 outcomes")
	if gamble == null: return
	_check(is_equal_approx(gamble.get_outcome_chance(0), 0.5), "'Pawn lottery' outcome chance is 50%")
	for outcome in 2:
		var setup := GameSetup.new()
		gamble.apply(setup, outcome)
		var expected := gamble.outcomes[outcome].add_types.size()
		_check(setup.piece_types.size() == expected, "'Pawn lottery' outcome %d applies as given" % outcome, str(setup.piece_types))

	var swap := _find_upgrade("Horseplay")
	var expected_types: Array[Piece.Type] = [Piece.Type.PAWN, Piece.Type.KNIGHT]
	_check(swap.get_piece_types() == expected_types, "'Horseplay' lists pawn and knight", str(swap.get_piece_types()))

func test_reward_pick() -> void:
	# Only one reward ("Find a friend"-style gains) may apply to an empty army;
	# pick must never repeat a reward or crash when few apply
	var empty := GameSetup.new()
	var picked := Rewards.pick(empty, 50)
	var seen := {}
	var ok := true
	for reward in picked:
		if seen.has(reward) or not reward.is_applicable(empty):
			ok = false
		seen[reward] = true
	_check(ok and picked.size() > 0, "Rewards.pick returns distinct applicable rewards", str(picked.size()))

	var none_apply := GameSetup.new()
	var saved := Rewards.rewards
	var no_rewards: Array[Reward] = []
	Rewards.rewards = no_rewards
	_check(Rewards.pick(none_apply, 3).is_empty(), "Rewards.pick with no rewards returns nothing")
	Rewards.rewards = saved

func test_jesters_are_rare() -> void:
	seed(1)
	var counts := {}
	for i in 5000:
		var type := PiecesGenerator.generate_piece_type(1000)
		counts[type] = counts.get(type, 0) + 1
	var ratio: float = counts.get(Piece.Type.JESTER, 0) / float(counts[Piece.Type.KNIGHT])
	_check(ratio > 0.2 and ratio < 0.4, "enemy armies have about 0.3 jesters per knight", str(ratio))

	for faction in Config.factions:
		var setup := GameSetup.new()
		setup.piece_types = faction.piece_types
		var offers := 0
		for i in 5000:
			if Rewards.pick(setup, 3).any(func(r: Reward): return r.get_piece_types().has(Piece.Type.JESTER)):
				offers += 1
		var chance := offers / 5000.0
		print("  jester offered to %s: %.1f%%" % [faction.name, chance * 100])
		_check(chance > 0.03 and chance < 0.2, "jesters are a rare reward for %s" % faction.name, str(chance))
	randomize()

func _pattern_has(pattern: MovePattern, offset: Vector2i, flags: int) -> bool:
	return pattern.squares.get(offset, 0) == flags

func test_move_patterns() -> void:
	var M := MovePattern.MOVE
	var C := MovePattern.CAPTURE
	var F := MovePattern.FIRST_MOVE_ONLY

	# Pawn (hard-coded moves): up is forward for the player
	var pawn := MovePattern.compute(Piece.Type.PAWN)
	_check(_pattern_has(pawn, Vector2i(0, -1), M), "pawn diagram: 1 forward is move-only")
	_check(_pattern_has(pawn, Vector2i(0, -2), M | F), "pawn diagram: 2 forward is first-move-only")
	_check(_pattern_has(pawn, Vector2i(1, -1), C) and _pattern_has(pawn, Vector2i(-1, -1), C), "pawn diagram: diagonal captures")
	_check(pawn.squares.size() == 4 and pawn.promotes, "pawn diagram: 4 squares and promotes", str(pawn.squares))

	# Berolina: diagonal moves (2 on first move), straight capture
	var bero := MovePattern.compute(Piece.Type.BEROLINA)
	_check(_pattern_has(bero, Vector2i(1, -1), M) and _pattern_has(bero, Vector2i(-2, -2), M | F), "berolina diagram: diagonal moves")
	_check(_pattern_has(bero, Vector2i(0, -1), C) and bero.squares.size() == 5, "berolina diagram: straight capture", str(bero.squares))

	# Rook: slides, captures at range, goes past the grid edge
	var rook := MovePattern.compute(Piece.Type.ROOK)
	_check(_pattern_has(rook, Vector2i(0, 3), M | C) and _pattern_has(rook, Vector2i(-3, 0), M | C), "rook diagram: full lines")
	_check(rook.squares.size() == 12 and rook.unbounded_dirs.size() == 4 and not rook.promotes, "rook diagram: 12 squares, 4 open lines")

	# Knight: 8 jumps, no open lines
	var knight := MovePattern.compute(Piece.Type.KNIGHT)
	_check(knight.squares.size() == 8 and _pattern_has(knight, Vector2i(1, -2), M | C) and knight.unbounded_dirs.is_empty(), "knight diagram: 8 jumps")

	# Berserker: no backward moves
	var bz := MovePattern.compute(Piece.Type.BERSERKER)
	_check(not bz.squares.has(Vector2i(0, 1)) and not bz.squares.has(Vector2i(1, 1)) and bz.squares.has(Vector2i(0, -3)), "berserker diagram: forward and sideways only")

	# Enemy pieces face down the board
	var enemy_pawn := MovePattern.compute(Piece.Type.PAWN, Team.ENEMY_AI)
	_check(_pattern_has(enemy_pawn, Vector2i(0, 1), M) and _pattern_has(enemy_pawn, Vector2i(0, 2), M | F) and _pattern_has(enemy_pawn, Vector2i(1, 1), C) and enemy_pawn.squares.size() == 4, "enemy pawn diagram: faces down", str(enemy_pawn.squares))
	var enemy_bz := MovePattern.compute(Piece.Type.BERSERKER, Team.ENEMY_AI)
	_check(not enemy_bz.squares.has(Vector2i(0, -1)) and enemy_bz.squares.has(Vector2i(0, 3)) and enemy_bz.unbounded_dirs.has(Vector2i(0, 1)), "enemy berserker diagram: faces down")

	# King: castling isn't shown
	var king := MovePattern.compute(Piece.Type.KING)
	_check(king.squares.size() == 8, "king diagram: 8 neighbours", str(king.squares))

## An 8x8 board with the given tiles missing. Kings sit in opposite corners.
func _board_with_holes(holes: Array[Vector2i], pawn: Piece) -> Board:
	var tiles: Array[Vector2i] = []
	for y in 8:
		for x in 8:
			if not holes.has(Vector2i(x, y)):
				tiles.append(Vector2i(x, y))
	var b := Board.new()
	b.tile_map.set_tiles(tiles)
	for piece: Piece in [pawn, Piece.new(Piece.Type.KING, Team.PLAYER, Vector2i(7, 7)), Piece.new(Piece.Type.KING, Team.ENEMY_AI, Vector2i(7, 0))]:
		b.piece_map.put_piece(piece.pos, piece)
	b.team_to_move = pawn.team
	return b

func _promo_count(b: Board, from: Vector2i, to: Vector2i) -> int:
	return b.get_available_moves_from(from).filter(func(m): return m.to == to and m.is_promotion()).size()

func test_promotion_zone() -> void:
	# A dead end inside the last 3 rows promotes, one row earlier doesn't
	for case: Array in [[1, 4], [2, 0]]:
		for team: Team in [Team.PLAYER, Team.ENEMY_AI]:
			var forward := Vector2i.UP if team.is_player() else Vector2i.DOWN
			var hole := Vector2i(2, case[0] if team.is_player() else 7 - case[0])
			var pawn := Piece.new(Piece.Type.PAWN, team, hole - forward * 2, Piece.MOVED)
			var b := _board_with_holes([hole], pawn)
			_check(_promo_count(b, pawn.pos, hole - forward) == case[1], "promotion zone: dead end on row %d (%s)" % [case[0] + 2, team])

	# A pawn facing a hole can step diagonally past it, but not onto a piece
	var blocked := Vector2i(2, 4)
	var b := _board_with_holes([blocked], Piece.new(Piece.Type.PAWN, Team.PLAYER, Vector2i(2, 5), Piece.MOVED))
	_check(_same(_dests(b.get_available_moves_from(Vector2i(2, 5))), [Vector2i(1, 4), Vector2i(3, 4)]), "pawn: steps around a hole")
	b.piece_map.put_piece(Vector2i(1, 4), Piece.new(Piece.Type.KNIGHT, Team.PLAYER, Vector2i(1, 4)))
	_check(_same(_dests(b.get_available_moves_from(Vector2i(2, 5))), [Vector2i(3, 4)]), "pawn: can't step around a hole onto a friendly piece")

	# En passant replaces the step onto the same square
	b = _board_with_holes([Vector2i(3, 2)], Piece.new(Piece.Type.PAWN, Team.PLAYER, Vector2i(3, 3), Piece.MOVED))
	b.piece_map.put_piece(Vector2i(4, 1), Piece.new(Piece.Type.PAWN, Team.ENEMY_AI, Vector2i(4, 1)))
	b.team_to_move = Team.ENEMY_AI
	b = b.perform_move(Move.new(Vector2i(4, 1), Vector2i(4, 3)))
	var moves := b.get_available_moves_from(Vector2i(3, 3))
	_check(_same(_dests(moves), [Vector2i(2, 2), Vector2i(4, 2)]), "pawn: en passant next to a hole keeps both squares", str(moves))
	_check(moves.size() == 2 and moves.any(func(m): return m.to == Vector2i(4, 2) and m.is_en_passant()), "pawn: en passant beats stepping around a hole", str(moves))

func test_board_generation() -> void:
	var problems: Dictionary[String, int] = {}
	var pawns := 0
	var cramped := 0
	var promotes_first_move := 0
	for i in 300:
		var is_boss := i % 3 == 0
		var player_types := Config.factions[i % 4].piece_types.duplicate()
		var enemy_types := PiecesGenerator.generate_piece_types(800 + i * 12)
		var num_pieces := player_types.size() + enemy_types.size() + 2
		var b := TilesGenerator.generate_boss_board(num_pieces) if is_boss else TilesGenerator.generate_board(num_pieces)
		var tiles := b.tile_map.get_all_tiles()
		var empty := 1.0 - float(num_pieces) / tiles.size()
		if empty < (Config.boss_empty_squares if is_boss else Config.min_empty_squares) - 0.001 and tiles.size() < 120:
			problems["too crowded"] = problems.get("too crowded", 0) + 1
		if tiles.size() < (Config.boss_min_tiles if is_boss else Config.min_tiles):
			problems["too small"] = problems.get("too small", 0) + 1
		if tiles[-1].y - tiles[0].y + 1 < (Config.boss_min_rows if is_boss else Config.min_rows):
			problems["too short"] = problems.get("too short", 0) + 1
		if _count_connected(b, tiles[0]) != tiles.size():
			problems["disconnected"] = problems.get("disconnected", 0) + 1
		if is_boss and tiles.any(func(t: Vector2i): return not b.tile_map.has_tile(Vector2i(11 - t.x, t.y)) or not b.tile_map.has_tile(Vector2i(t.x, 11 - t.y))):
			problems["not mirrored"] = problems.get("not mirrored", 0) + 1
		if is_boss and range(tiles[0].y, tiles[-1].y + 1).any(func(y: int): return not b.tile_map.has_tile(Vector2i(5, y))):
			problems["split in two"] = problems.get("split in two", 0) + 1

		b = PiecesGenerator.populate_board(b, player_types, enemy_types)
		if b.piece_map.get_all_pieces().size() != num_pieces:
			problems["not populated"] = problems.get("not populated", 0) + 1
		for piece in b.piece_map.get_all_pieces():
			if PieceRules.get_rule(piece.type).can_promote:
				pawns += 1
				if b.tile_map.runway(piece.pos, piece.team) < PiecesGenerator.min_pawn_runway(b):
					cramped += 1
				if PiecesGenerator.can_promote_first_move(piece, b):
					promotes_first_move += 1
		if not _pawns_are_in_front(b):
			problems["pawn behind a piece"] = problems.get("pawn behind a piece", 0) + 1
	_check(problems.is_empty(), "boards: big enough, connected and populated", str(problems))
	# Crowded small boards occasionally leave no better square
	_check(promotes_first_move <= 2, "boards: pawns almost never start one move from promoting", "%d of %d" % [promotes_first_move, pawns])
	_check(cramped < pawns * 0.03, "boards: pawns start with room", "%d of %d cramped" % [cramped, pawns])

func test_board_shapes() -> void:
	var row_counts: Dictionary[int, int] = {}
	var hourglasses := 0
	var round_boards := 0
	var narrow := 0
	for i in 300:
		var widths: Dictionary[int, int] = {}
		for tile in TilesGenerator.generate_board(18).tile_map.get_all_tiles():
			widths[tile.y] = widths.get(tile.y, 0) + 1
		var rows: Array = widths.values()
		row_counts[rows.size()] = row_counts.get(rows.size(), 0) + 1
		var middle: float = (rows[(rows.size() - 1) / 2] + rows[rows.size() / 2]) / 2.0
		var ends: float = (rows[0] + rows[1] + rows[-2] + rows[-1]) / 4.0
		if middle < ends:
			hourglasses += 1
		elif middle > ends:
			round_boards += 1
		if rows.min() < 3:
			narrow += 1
	_check(range(Config.min_rows, Config.max_rows + 1).all(func(r: int): return row_counts.has(r)), "shapes: every row count appears", str(row_counts))
	_check(row_counts.keys().max() <= Config.max_rows, "shapes: small armies don't get extra rows", str(row_counts))
	_check(hourglasses > 45 and round_boards > 45, "shapes: both hourglass and round", "%d hourglass, %d round" % [hourglasses, round_boards])
	_check(narrow == 0, "shapes: every row is at least 3 wide", "%d of 300" % narrow)

func test_can_promote_first_move() -> void:
	# Tiles in the last three rows only promote when there is nothing ahead of them
	for entry: Array in [["P", Vector2i(2, 2), true], ["P", Vector2i(2, 3), false], ["B", Vector2i(2, 1), false]]:
		var b := _board("""
k....
.....
.....
.....
....K""")
		var piece := Piece.new(Piece.Type.PAWN if entry[0] == "P" else Piece.Type.BISHOP, Team.PLAYER, entry[1])
		_check(PiecesGenerator.can_promote_first_move(piece, b) == entry[2], "first move: %s at %v" % [entry[0], entry[1]])
	var corner := _board("""
k....
.....
.....
.....
....K""")
	var tiles := corner.tile_map.get_all_tiles()
	# The pawn has three tiles ahead of it, but could capture onto (1, 2), which is a dead end
	tiles.erase(Vector2i(1, 1))
	corner.tile_map = BoardTileMap.new()
	corner.tile_map.set_tiles(tiles)
	_check(PiecesGenerator.can_promote_first_move(Piece.new(Piece.Type.PAWN, Team.PLAYER, Vector2i(2, 3)), corner), "first move: capturing onto a promotion square counts")
	_check(not PiecesGenerator.can_promote_first_move(Piece.new(Piece.Type.BEROLINA, Team.PLAYER, Vector2i(3, 3)), corner), "first move: a berolina two rows away is fine")
	_check(PiecesGenerator.can_promote_first_move(Piece.new(Piece.Type.BEROLINA, Team.PLAYER, Vector2i(2, 2)), corner), "first move: a berolina's two-square diagonal counts")

func test_pieces_not_boxed_in() -> void:
	var b := _board("""
k....
.....
....K
.....
B.B..""")
	_check(not PiecesGenerator.is_boxed_in(b.piece_map.get_piece(Vector2i(0, 4)), b), "boxed in: a corner is fine")
	var tiles := b.tile_map.get_all_tiles()
	tiles.erase(Vector2i(1, 3))
	b.tile_map = BoardTileMap.new()
	b.tile_map.set_tiles(tiles)
	_check(PiecesGenerator.is_boxed_in(b.piece_map.get_piece(Vector2i(0, 4)), b), "boxed in: a hole traps a cornered bishop")
	_check(not PiecesGenerator.is_boxed_in(b.piece_map.get_piece(Vector2i(2, 4)), b), "boxed in: one way out is enough")

	var boxed_in := 0
	for i in 300:
		var player_types := Config.factions[i % 4].piece_types
		var enemy_types := PiecesGenerator.generate_piece_types(800 + i * 8)
		var num_pieces := player_types.size() + enemy_types.size() + 2
		b = TilesGenerator.generate_boss_board(num_pieces) if i % 3 == 0 else TilesGenerator.generate_board(num_pieces)
		b = PiecesGenerator.populate_board(b, player_types, enemy_types)
		for piece in b.piece_map.get_all_pieces():
			if PiecesGenerator.is_boxed_in(piece, b):
				boxed_in += 1
	_check(boxed_in <= 2, "boxed in: almost never happens on generated boards", "%d pieces" % boxed_in)

## With an odd number of tiles there is a middle one that belongs to neither half.
## These armies fill their halves, so they would often both use it.
func test_armies_never_overlap() -> void:
	var tiles: Array[Vector2i] = []
	for y in 9:
		for x in 3:
			tiles.append(Vector2i(x, y))
	var b := Board.new()
	b.tile_map.set_tiles(tiles)
	var types: Array[Piece.Type] = []
	for i in 12:
		types.append(Piece.Type.KNIGHT if i < 9 else Piece.Type.PAWN)
	var overlaps := 0
	for i in 200:
		tiles.shuffle()
		tiles.sort_custom(PiecesGenerator.sort_tiles_by_y)
		var used: Dictionary[Vector2i, bool] = {}
		var pieces := PiecesGenerator.generate_army(types, b, Team.PLAYER, tiles) + PiecesGenerator.generate_army(types, b, Team.ENEMY_AI, tiles)
		for piece in pieces:
			used[piece.pos] = true
		if used.size() != pieces.size():
			overlaps += 1
	_check(overlaps == 0, "boards: armies never share a square", "%d of 200 overlapped" % overlaps)

func test_sides() -> void:
	var random_sides := Config.difficulties.map(func(d: Difficulty): return d.random_side)
	_check(random_sides == [false, false, true, true], "sides: only harder difficulties are random", str(random_sides))
	if not Bosses.loaded:
		Bosses.load_bosses()
	var boss_sides := range(Bosses.count()).map(func(i: int): return Bosses.get_boss(i).is_white)
	_check(boss_sides == [false, false, true], "sides: only the Hollow King plays white", str(boss_sides))
	for player_is_white: bool in [true, false]:
		Team.player_is_white = player_is_white
		var b := PiecesGenerator.populate_classic_board(TilesGenerator.generate_classic_board())
		_check(Team.white() == (Team.PLAYER if player_is_white else Team.ENEMY_AI), "sides: white moves first")
		for piece in b.piece_map.get_all_pieces():
			if piece.type == Piece.Type.QUEEN:
				var on_light := (piece.pos.x + piece.pos.y) % 2 == 0
				_check(on_light == piece.team.is_white(), "sides: queens start on their own color")
	Team.player_is_white = true

func test_first_move_checkmate() -> void:
	var b := TilesGenerator.generate_classic_board()
	for piece: Piece in [
		Piece.new(Piece.Type.KING, Team.PLAYER, Vector2i(0, 7)),
		Piece.new(Piece.Type.KING, Team.ENEMY_AI, Vector2i(7, 0)),
		Piece.new(Piece.Type.ROOK, Team.ENEMY_AI, Vector2i(6, 6)),
		Piece.new(Piece.Type.ROOK, Team.ENEMY_AI, Vector2i(5, 0)),
	]:
		b.piece_map.put_piece(piece.pos, piece)
	_check(not PiecesGenerator.enemy_can_mate_first(b), "first move: no checkmate when the player starts")
	Team.player_is_white = false
	_check(PiecesGenerator.enemy_can_mate_first(b), "first move: finds the enemy's checkmate")
	b.piece_map.remove_piece(Vector2i(6, 6))
	_check(not PiecesGenerator.enemy_can_mate_first(b), "first move: a plain check is fine")
	Team.player_is_white = true

func _threats(b: Board, from: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for piece: Piece in b.get_check_threats(from):
		result.append(piece.pos)
	result.sort()
	return result

func test_check_threats() -> void:
	var b := _board("""
k...r...
........
........
b.......
........
........
...PN...
R...K...""")
	_check(_same(_threats(b, Vector2i(4, 6)), [Vector2i(4, 0)]), "threats: a pinned knight blames the rook")
	_check(_same(_threats(b, Vector2i(3, 6)), [Vector2i(0, 3)]), "threats: a pinned pawn blames the bishop")
	_check(_threats(b, Vector2i(0, 7)).is_empty(), "threats: a free rook blames nothing")

	b = _board("""
k...r...
........
........
b.......
........
........
P..P....
....K...""")
	_check(_same(_threats(b, Vector2i(0, 6)), [Vector2i(4, 0)]), "threats: in check, a far pawn blames the attacker")
	_check(_same(_threats(b, Vector2i(3, 6)), [Vector2i(0, 3), Vector2i(4, 0)]), "threats: a pinned pawn in check blames both")

func _pawns_are_in_front(b: Board) -> bool:
	for team: Team in [Team.PLAYER, Team.ENEMY_AI]:
		var pawn_rows: Array[int] = []
		var piece_rows: Array[int] = []
		for piece in b.piece_map.get_team_pieces(team):
			var rows := pawn_rows if PieceRules.get_rule(piece.type).can_promote else piece_rows
			rows.append(b.tile_map.rows_to_far_edge(piece.pos, team))
		if not pawn_rows.is_empty() and pawn_rows.max() > piece_rows.min():
			return false
	return true

func _count_connected(b: Board, start: Vector2i) -> int:
	var seen: Dictionary[Vector2i, bool] = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var pos: Vector2i = queue.pop_back()
		for dir in TilesGenerator.DIRECTIONS:
			if b.tile_map.has_tile(pos + dir) and not seen.has(pos + dir):
				seen[pos + dir] = true
				queue.append(pos + dir)
	return seen.size()
