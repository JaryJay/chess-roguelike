class_name TestAchievements extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

## Stands in for the Android plugin
class FakePlayGames extends Object:
	signal userAuthenticated(is_authenticated: bool)
	signal achievementsLoaded(json: String)
	var can_sign_in := true
	var stored := "[]"
	var calls: Array = []
	func initialize() -> void: pass
	func isAuthenticated() -> void: userAuthenticated.emit(can_sign_in)
	func signIn() -> void: userAuthenticated.emit(can_sign_in)
	func loadAchievements(_force: bool) -> void: achievementsLoaded.emit(stored)
	func unlockAchievement(id: String) -> void: calls.append(id)
	func setAchievementSteps(id: String, steps: int) -> void: calls.append([id, steps])
	func showAchievements() -> void: calls.append("show")

## Stands in for the iOS plugin
class FakeGameCenter extends Object:
	var ready := false
	var can_sign_in := true
	var events: Array = []
	var stored := {}
	var calls: Array = []
	func authenticate() -> Error:
		if not ready:
			return FAILED
		events.append({"type": "authentication", "result": "ok" if can_sign_in else "error"})
		return OK
	func get_pending_event_count() -> int: return events.size()
	func pop_pending_event() -> Variant: return events.pop_front()
	func request_achievements() -> void:
		events.append({"type": "achievements", "result": "ok",
			"names": PackedStringArray(stored.keys()), "progress": PackedFloat32Array(stored.values())})
	func award_achievement(params: Dictionary) -> Error:
		calls.append([params["name"], params["progress"]])
		return OK
	func show_game_center(params: Dictionary) -> Error:
		calls.append(params["view"])
		return OK

var _passed := 0
var _failed := 0
var _errors := ErrorCounter.new()
var _unlocked: Array[String] = []

func _ready() -> void:
	OS.add_logger(_errors)
	Config.load_config()
	PieceRules.load_pieces()
	Bosses.load_bosses()
	AchievementLibrary.load_achievements()
	Achievements.path = "user://test_achievements.cfg"
	Achievements.unlocked.connect(func(a: Achievement): _unlocked.append(a.id))

	test_data()
	test_winning()
	test_runs()
	test_classic()
	test_pawn_mate()
	test_underpromotion()
	test_counting()
	test_sharing()
	test_saving()
	test_old_save()
	await test_play_games()
	await test_game_center()
	# Opens another scene, which has to wait until this one is ready
	await get_tree().process_frame
	test_viewing_shared()
	_reset()
	OS.remove_logger(_errors)
	_check(_errors.errors.is_empty(), "no script errors", str(_errors.errors))

	print("TestAchievements: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		printerr("FAIL ", label, " ", detail)

func _reset() -> void:
	if Achievements.store:
		Achievements.store.free()
		Achievements.store = null
	if FileAccess.file_exists(Achievements.path):
		DirAccess.remove_absolute(Achievements.path)
	Achievements._load()
	_unlocked.clear()

func _setup(fight := 1, faction := 0, difficulty := 0) -> GameSetup:
	var setup := GameSetup.new()
	setup.faction = Config.factions[faction]
	setup.difficulty = Config.difficulties[difficulty]
	setup.is_boss_fight = fight % GameSetup.BOSS_INTERVAL == 0
	setup.boss_index = fight / GameSetup.BOSS_INTERVAL - 1 if setup.is_boss_fight else -1
	return setup

## A long fight in which something was lost, so that it only earns what every win does
func _stats() -> RunStats:
	var stats := RunStats.new()
	stats.start_fight()
	stats.moves = 30
	stats.lost = 1
	return stats

func _board(pieces: Array = []) -> Board:
	var board := TilesGenerator.generate_classic_board()
	board.team_to_move = Team.PLAYER
	for p: Array in [[Piece.Type.KING, Team.ENEMY_AI, Vector2i(4, 0)], [Piece.Type.KING, Team.PLAYER, Vector2i(4, 7)]] + pieces:
		board.piece_map.put_piece(p[2], Piece.new(p[0], p[1], p[2]))
	return board

func _win(setup: GameSetup, stats: RunStats, board := _board(), moves: Array[Move] = [], result := Match.Result.WIN) -> void:
	var record := GameRecord.create(setup, 1, _board())
	record.moves = moves
	record.result = result
	_unlocked.clear()
	Achievements.record_fight(setup, stats, record, board)
	_unlocked.sort()

func test_data() -> void:
	var ids := {}
	for achievement in AchievementLibrary.achievements:
		ids[achievement.id] = true
		_check(ResourceLoader.exists("res://frontend/%s/textures/%s.tres" % Array(achievement.icon.split("/"))), "data: %s has an icon" % achievement.id)
	_check(ids.size() == AchievementLibrary.achievements.size(), "data: IDs are unique")
	for faction in Config.factions:
		_check(ids.has("run_" + faction.name), "data: %s has an achievement" % faction.name)
	for i in Bosses.count():
		_check(ids.has("boss_%d" % (i + 1)), "data: boss %d has an achievement" % (i + 1))

func test_winning() -> void:
	_reset()
	_win(_setup(), _stats(), _board(), [], Match.Result.LOSE)
	_check(_unlocked.is_empty(), "losing earns nothing", str(_unlocked))
	_win(_setup(), _stats())
	_check(_unlocked == ["first_win"], "first win", str(_unlocked))
	_win(_setup(), _stats())
	_check(_unlocked.is_empty(), "only unlocked once", str(_unlocked))
	var stats := RunStats.new()
	stats.moves = 50
	stats.lost = 4
	stats.start_fight()
	stats.moves += AchievementLibrary.FAST_WIN_MOVES
	_win(_setup(), stats)
	_check(_unlocked == ["fast_win", "flawless"], "earlier fights don't count against a fast, flawless win", str(_unlocked))

func test_runs() -> void:
	_reset()
	_win(_setup(), _stats())
	_win(_setup(5), _stats())
	_check(_unlocked == ["boss_1"], "first boss", str(_unlocked))
	_win(_setup(10), _stats())
	_check(_unlocked == ["boss_2"], "second boss", str(_unlocked))
	_win(_setup(15, 3, 1), _stats())
	_check(_unlocked == ["boss_3", "run_the_squad"], "winning a run", str(_unlocked))
	_win(_setup(15, 2, 2), _stats())
	_check(_unlocked == ["run_master", "run_military"], "winning on Master", str(_unlocked))
	_reset()
	_win(_setup(15, 0, 3), _stats())
	_check(_unlocked == ["boss_3", "first_win", "run_grandmaster", "run_master", "run_monarchy"], "Grandmaster includes Master", str(_unlocked))

func test_classic() -> void:
	_reset()
	var setup := GameSetup.new()
	setup.classic_mode = true
	setup.difficulty = Config.difficulties[0]
	_win(setup, RunStats.new())
	_check(_unlocked == ["classic_win"], "classic wins are separate", str(_unlocked))

func test_pawn_mate() -> void:
	_reset()
	_win(_setup(), _stats())
	var from := Vector2i(3, 2)
	var to := Vector2i(3, 1)
	_win(_setup(), _stats(), _board([[Piece.Type.ROOK, Team.PLAYER, Vector2i(4, 5)], [Piece.Type.QUEEN, Team.PLAYER, to]]), [Move.new(from, to)])
	_check(_unlocked.is_empty(), "checkmate with a queen", str(_unlocked))
	_win(_setup(), _stats(), _board([[Piece.Type.PAWN, Team.PLAYER, Vector2i(3, 5)]]), [Move.new(from, Vector2i(3, 5))])
	_check(_unlocked.is_empty(), "stalemate with a pawn", str(_unlocked))
	_win(_setup(), _stats(), _board([[Piece.Type.PAWN, Team.PLAYER, to]]), [Move.new(from, to)])
	_check(_unlocked == ["pawn_mate"], "checkmate with a pawn", str(_unlocked))

func test_underpromotion() -> void:
	_reset()
	var quiet := Move.new(Vector2i(0, 6), Vector2i(0, 5))
	var queen := Move.new(Vector2i(0, 1), Vector2i(0, 0), 0, Piece.Type.QUEEN)
	var knight := Move.new(Vector2i(0, 1), Vector2i(0, 0), 0, Piece.Type.KNIGHT)
	_win(_setup(), _stats(), _board(), [queen, knight], Match.Result.LOSE)
	_check(_unlocked.is_empty(), "the enemy's underpromotion doesn't count", str(_unlocked))
	_win(_setup(), _stats(), _board(), [quiet, queen, knight], Match.Result.LOSE)
	_check(_unlocked == ["underpromotion"], "underpromotion counts even in a loss", str(_unlocked))

func test_counting() -> void:
	_reset()
	var captures := AchievementLibrary.find("captures")
	var stats := RunStats.new()
	stats.captured = 7
	stats.start_fight()
	stats.moves = 20
	stats.captured += 200
	_win(_setup(), stats, _board(), [], Match.Result.LOSE)
	_check(Achievements.get_progress(captures) == 200, "only this fight's captures are added")
	_win(_setup(), stats, _board(), [], Match.Result.LOSE)
	_check(Achievements.get_progress(captures) == 200, "the same fight isn't counted twice")
	stats.start_fight()
	stats.moves += 20
	stats.captured += 400
	_win(_setup(), stats, _board(), [], Match.Result.LOSE)
	_check(Achievements.get_progress(captures) == 500 and _unlocked == ["captures"], "unlocked at the goal", str(_unlocked))

func _played_record() -> GameRecord:
	var record := GameRecord.create(_setup(), 1, _board())
	record.moves = [_board().get_available_moves()[0]]
	record.conceded = true
	return record

func test_sharing() -> void:
	_reset()
	var panel: ReplayPanel = load("res://frontend/replay/replay_panel.tscn").instantiate()
	add_child(panel)
	panel._record = _played_record()
	panel._on_share_button_pressed()
	_check(_unlocked == ["share_fight"], "sharing a fight", str(_unlocked))
	panel._on_share_button_pressed()
	_check(_unlocked.size() == 1, "sharing again earns nothing more", str(_unlocked))
	panel.free()

func test_viewing_shared() -> void:
	_reset()
	ReplayLibrary.dir = "user://test_achievement_replays"
	var record := _played_record()
	_check(not _open_shared("not a replay") and _unlocked.is_empty(), "pasting something else earns nothing", str(_unlocked))
	ReplayLibrary.save(record, false)
	_check(_open_shared(record.share_text()) and _unlocked.is_empty(), "pasting your own saved fight earns nothing", str(_unlocked))
	ReplayLibrary.delete(record)
	_check(_open_shared(record.share_text()) and _unlocked == ["view_shared"], "viewing a shared fight", str(_unlocked))
	ReplayLibrary.delete(record)

## Returns whether the replay opened
func _open_shared(text: String) -> bool:
	var screen: ReplaysScreen = load("res://frontend/replay/replays_screen.tscn").instantiate()
	add_child(screen)
	screen.open_shared(text)
	screen.free()
	var viewers := get_tree().root.get_children().filter(func(n: Node): return n is ReplayViewer)
	for viewer: Node in viewers:
		viewer.free()
	return not viewers.is_empty()

func test_saving() -> void:
	_reset()
	var stats := _stats()
	stats.captured = 12
	_win(_setup(), stats)
	Achievements._load()
	_check(Achievements.is_unlocked(AchievementLibrary.find("first_win")), "saved: unlocked")
	_check(Achievements.get_progress(AchievementLibrary.find("captures")) == 12, "saved: progress")
	_win(_setup(), RunStats.from_dict(stats.to_dict()))
	_check(Achievements.get_progress(AchievementLibrary.find("wins")) == 1, "saved: returning to a finished fight doesn't count it again")

func test_old_save() -> void:
	var stats := _stats()
	stats.captured = 40
	var data := stats.to_dict()
	for key: String in ["fight_start_captured", "fight_start_lost", "fight_start_promotions"]:
		data.erase(key)
	var loaded := RunStats.from_dict(data)
	_check(loaded.fight_captured() == 0 and loaded.fight_lost() == 1, "older saves don't earn for earlier fights")

func test_play_games() -> void:
	_reset()
	_win(_setup(), _stats())
	AchievementLibrary.find("first_win").google_id = "G1"
	AchievementLibrary.find("boss_1").google_id = "G2"
	AchievementLibrary.find("wins").google_id = "G3"
	var plugin := FakePlayGames.new()
	plugin.stored = JSON.stringify([
		{"achievementId": "G2", "state": "STATE_UNLOCKED"}, {"achievementId": "G3", "state": "STATE_REVEALED", "currentSteps": 0}])
	_unlocked.clear()
	Achievements.use_store(PlayGamesStore.new(plugin))
	await _frames()
	_check(plugin.calls == ["G1", ["G3", 1]], "Google: earlier progress is sent after signing in", str(plugin.calls))
	_check(Achievements.is_unlocked(AchievementLibrary.find("boss_1")) and _unlocked.is_empty(), "Google: a reinstalled game quietly gets its achievements back")
	plugin.calls.clear()
	_win(_setup(), _stats())
	_check(plugin.calls == [["G3", 2]], "Google: new progress is sent", str(plugin.calls))
	plugin.calls.clear()
	Achievements.store.open()
	_check(plugin.calls == ["show"], "Google: opens")

	var messages: Array[String] = []
	Achievements.store.open_failed.connect(func(m: String): messages.append(m))
	plugin.can_sign_in = false
	plugin.isAuthenticated()
	await _frames()
	plugin.calls.clear()
	_win(_setup(), _stats())
	_check(plugin.calls.is_empty() and messages.is_empty(), "Google: nothing is sent while signed out", str(plugin.calls))
	Achievements.store.open()
	await _frames()
	_check(messages.size() == 1, "Google: says when signing in fails")
	plugin.can_sign_in = true
	Achievements.store.open()
	await _frames()
	_check(plugin.calls.has("show") and plugin.calls.has(["G3", 3]), "Google: signing in later catches up", str(plugin.calls))
	_reset()
	plugin.free()

func test_game_center() -> void:
	_reset()
	_win(_setup(), _stats())
	var plugin := FakeGameCenter.new()
	plugin.stored = {"captures": 29.0, "wins": 1.0, "removed_one": 100.0}
	var store := GameCenterStore.new(plugin)
	Achievements.use_store(store)
	store._poll()
	_check(not store.signed_in, "Apple: waits for the window")
	plugin.ready = true
	store._poll()
	_check(store.signed_in and plugin.calls == [["first_win", 100.0]], "Apple: earlier progress is sent after signing in", str(plugin.calls))
	_check(Achievements.get_progress(AchievementLibrary.find("captures")) == 145, "Apple: percentages become counts")
	plugin.calls.clear()
	_win(_setup(), _stats())
	_check(plugin.calls == [["wins", 2.0]], "Apple: new progress is sent", str(plugin.calls))
	store.open()
	_check(plugin.calls.back() == "achievements", "Apple: opens")
	_reset()
	plugin.free()

func _frames() -> void:
	for i in 4:
		await get_tree().process_frame
