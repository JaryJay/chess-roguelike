extends Node

## Plays moves in the real game scene and checks which sounds they make.
##
## User args (after --):
##   --quit-after-tests   quit when done

const SPAWN_TIME := 2.5

var _game: Game
var _grid_helper := TestAI.new()
var _heard: Array[StringName] = []
var _passed := 0
var _failed := 0

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	Bosses.load_bosses()
	RunSave.path = "user://test_sounds.save"
	Sounds.played.connect(func(sound: StringName): _heard.append(sound))

	await _test_moves()
	await _test_promotion()
	await _test_game_over()
	await _test_button()
	_test_files()

	_game.queue_free()
	_grid_helper.free()
	RunSave.delete()
	print("TestSounds: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _test_moves() -> void:
	const GRID := """
k..r....
........
...p....
........
........
.R......
P.......
.......K"""
	await _open(GRID)
	_play(Vector2i(0, 6), Vector2i(0, 5))
	_check(_heard.is_empty(), "a move is silent until the piece lands")
	await _expect([&"move"], "a move")

	await _open(GRID)
	_play(Vector2i(1, 5), Vector2i(1, 2))
	await _expect([&"move"], "a longer move")
	_play_enemy(Vector2i(3, 2), Vector2i(3, 3))
	await _expect([&"move"], "the enemy's move")
	_play(Vector2i(1, 2), Vector2i(1, 0))
	await _expect([&"check"], "a check")

	await _open("""
k..r....
........
........
........
...p....
.R.R....
P.......
.......K""")
	_play(Vector2i(3, 5), Vector2i(3, 4))
	await _expect([&"capture"], "a capture")

	Settings.sound_enabled = false
	_play_enemy(Vector2i(3, 0), Vector2i(3, 4))
	await _expect([], "a capture with sound turned off")
	Settings.sound_enabled = true

func _test_promotion() -> void:
	await _open("""
........
P......k
........
........
........
........
........
K.......""")
	var node := _board().piece_nodes.get_piece_node_by_pos(Vector2i(0, 1))
	_board().perform_move_action(MoveAction.new(node.id(), Vector2i(0, 0), 0, Piece.Type.QUEEN))
	await _expect([&"promotion"], "a promotion")

func _test_game_over() -> void:
	await _open("""
.......k
R.......
.R......
........
........
........
........
K.......""")
	_play(Vector2i(1, 2), Vector2i(1, 0))
	await _expect([&"win"], "checkmate", 0.8)

	await _open("""
.......k
........
........
........
........
.r......
r.......
.......K""")
	_board().b.team_to_move = Team.ENEMY_AI
	_play_enemy(Vector2i(1, 5), Vector2i(1, 7))
	await _expect([&"loss"], "being checkmated", 0.8)

func _test_button() -> void:
	_heard.clear()
	var button := Button.new()
	add_child(button)
	button.pressed.emit()
	await _expect([&"button"], "a button")
	button.queue_free()
	_check(_board().promotion_ui.get_node("Center/Panel/Choices/QueenButton").is_in_group(Sounds.SILENT_GROUP), "choosing a promotion only makes the piece's sound")

func _test_files() -> void:
	for sound: StringName in Sounds.VARIANTS:
		var count: int = Sounds.VARIANTS[sound]
		_check(not ResourceLoader.exists("res://assets/audio/%s_%d.wav" % [sound, count + 1]), "every recording of %s is used" % sound)

func _expect(sounds: Array[StringName], label: String, time := 0.4) -> void:
	await get_tree().create_timer(time).timeout
	_check(_heard == sounds, "%s plays %s (heard %s)" % [label, sounds, _heard])
	_heard.clear()

func _play(from: Vector2i, to: Vector2i) -> void:
	_board()._select_piece_node(_board().piece_nodes.get_piece_node_by_pos(from))
	var target: PieceNode = _board().piece_nodes.get_piece_node_by_pos(to)
	_check(_board()._attempt_move_to(to, target), "played %v to %v" % [from, to])

func _play_enemy(from: Vector2i, to: Vector2i) -> void:
	for move: Move in _board().b.get_available_moves_from(from):
		if move.to == to:
			_board()._on_ai_thread_move_found(move)
			return
	_check(false, "the enemy can play %v to %v" % [from, to])

func _open(grid: String) -> void:
	if _game:
		_game.queue_free()
		await get_tree().create_timer(0.1).timeout
		GameCamera._instance = null
	var save := RunSave.new()
	save.game_setup = GameSetup.new()
	save.game_setup.difficulty = Config.difficulties[0]
	save.game_setup.faction = Config.factions[0]
	save.fight_number = 1
	save.stats = RunStats.new()
	save.player_is_white = true
	save.board = _grid_helper.create_board_from_grid(grid)
	_game = load("res://frontend/game.tscn").instantiate()
	add_child(_game)
	_game.init_with_save(save)
	_board().ai_thread2.move_found.disconnect(_board()._on_ai_thread_move_found)
	await get_tree().create_timer(SPAWN_TIME).timeout
	_heard.clear()

func _board() -> BoardNode:
	return _game.board

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label)
