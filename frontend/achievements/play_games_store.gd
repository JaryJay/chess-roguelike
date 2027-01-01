class_name PlayGamesStore extends AchievementStore

## Google Play Games, through the plugin in addons/GodotPlayGameServices.
## Talks to the plugin directly, since it only exists in Android builds that have a game ID.

const SINGLETON := "GodotPlayGameServices"

var _plugin: Object
var _opening := false

static func is_available() -> bool:
	return Engine.has_singleton(SINGLETON)

func _init(plugin: Object = null) -> void:
	display_name = "Google Play"
	_plugin = plugin if plugin else Engine.get_singleton(SINGLETON)

func start() -> void:
	_plugin.connect("userAuthenticated", _on_user_authenticated, CONNECT_DEFERRED)
	_plugin.connect("achievementsLoaded", _on_achievements_loaded, CONNECT_DEFERRED)
	_plugin.initialize()
	# Google signs players in by itself when the game starts
	_plugin.isAuthenticated()

func report(achievement: Achievement, progress: int) -> void:
	if achievement.google_id.is_empty():
		return
	if achievement.goal > 1:
		_plugin.setAchievementSteps(achievement.google_id, progress)
	else:
		_plugin.unlockAchievement(achievement.google_id)

func open() -> void:
	if signed_in:
		_plugin.showAchievements()
	else:
		_opening = true
		_plugin.signIn()

func _on_user_authenticated(is_authenticated: bool) -> void:
	signed_in = is_authenticated
	if signed_in:
		_plugin.loadAchievements(true)
	if _opening:
		_opening = false
		if signed_in:
			_plugin.showAchievements()
		else:
			open_failed.emit("Couldn't sign in to Google Play Games.")

func _on_achievements_loaded(json: String) -> void:
	var progress: Dictionary[String, int] = {}
	var entries = JSON.parse_string(json)
	if entries is Array:
		for entry: Dictionary in entries:
			for achievement in AchievementLibrary.achievements:
				if achievement.google_id and achievement.google_id == entry.get("achievementId"):
					progress[achievement.id] = achievement.goal if entry.get("state") == "STATE_UNLOCKED" \
						else int(entry.get("currentSteps", 0))
	progress_loaded.emit(progress)
