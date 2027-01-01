extends Node

## Keeps the player's achievements on the device, and copies them to and from Google Play or
## Game Center while signed in there. They work the same without either.

signal unlocked(achievement: Achievement)
signal changed

var path := "user://achievements.cfg"
## Null where there is no store to report to, such as on computers
var store: AchievementStore
var _progress: Dictionary = {}
## The last fight that was counted, since leaving right after a fight ends it again on return
var _last_fight := ""

func start() -> void:
	_load()
	if store == null:
		if PlayGamesStore.is_available():
			use_store(PlayGamesStore.new())
		elif GameCenterStore.is_available():
			use_store(GameCenterStore.new())

func use_store(new_store: AchievementStore) -> void:
	store = new_store
	store.progress_loaded.connect(_sync)
	add_child(store)
	store.start()

func get_progress(achievement: Achievement) -> int:
	return mini(_progress.get(achievement.id, 0), achievement.goal)

func is_unlocked(achievement: Achievement) -> bool:
	return get_progress(achievement) == achievement.goal

## Does nothing until the achievements are loaded, so that tests don't earn any
func record_fight(setup: GameSetup, stats: RunStats, record: GameRecord, board: Board) -> void:
	var fight := "%s:%d" % [stats.run_id, stats.moves]
	if fight == _last_fight:
		return
	_last_fight = fight
	_add(AchievementLibrary.earned_in_fight(setup, stats, record, board))

## For achievements that aren't about playing a fight. Does nothing if it's already unlocked.
func earn(id: String) -> void:
	_add({id: 1})

## Takes how much to add to each achievement, by ID.
func _add(earned: Dictionary[String, int]) -> void:
	var improved: Array[Achievement] = []
	for achievement in AchievementLibrary.achievements:
		if earned.has(achievement.id) and not is_unlocked(achievement):
			_progress[achievement.id] = mini(get_progress(achievement) + earned[achievement.id], achievement.goal)
			improved.append(achievement)
	if improved.is_empty():
		return
	_save()
	changed.emit()
	for achievement in improved:
		if store and store.signed_in:
			store.report(achievement, get_progress(achievement))
		if is_unlocked(achievement):
			unlocked.emit(achievement)

## Keeps the better of the two, which covers both reinstalling the game and playing offline
func _sync(stored: Dictionary[String, int]) -> void:
	for achievement in AchievementLibrary.achievements:
		var theirs: int = mini(stored.get(achievement.id, 0), achievement.goal)
		var ours := get_progress(achievement)
		if theirs > ours:
			_progress[achievement.id] = theirs
		elif ours > theirs:
			store.report(achievement, ours)
	_save()
	changed.emit()

func _load() -> void:
	_progress = {}
	_last_fight = ""
	var config := ConfigFile.new()
	if config.load(path) == OK:
		_progress = config.get_value("achievements", "progress", {})
		_last_fight = config.get_value("achievements", "last_fight", "")

func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("achievements", "progress", _progress)
	config.set_value("achievements", "last_fight", _last_fight)
	# Written elsewhere first, so that being killed halfway can't lose everything
	var error := config.save(path + ".tmp")
	if error == OK:
		error = DirAccess.rename_absolute(path + ".tmp", path)
	if error != OK:
		push_error("Failed to save the achievements: %s" % error_string(error))
