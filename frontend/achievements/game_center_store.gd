class_name GameCenterStore extends AchievementStore

## Apple's Game Center, through the plugin in ios/plugins/GameCenter.
## The plugin has no signals, so its events have to be polled.

const SINGLETON := "GameCenter"
const POLL_INTERVAL := 0.5

var _plugin: Object
var _asked_to_sign_in := false

static func is_available() -> bool:
	return Engine.has_singleton(SINGLETON)

func _init(plugin: Object = null) -> void:
	display_name = "Game Center"
	_plugin = plugin if plugin else Engine.get_singleton(SINGLETON)

func start() -> void:
	var timer := Timer.new()
	timer.timeout.connect(_poll)
	add_child(timer)
	timer.start(POLL_INTERVAL)

func report(achievement: Achievement, progress: int) -> void:
	_plugin.award_achievement({
		"name": achievement.id,
		"progress": 100.0 * progress / achievement.goal,
		# The game shows its own
		"show_completion_banner": false,
	})

func open() -> void:
	if signed_in:
		_plugin.show_game_center({"view": "achievements"})
	else:
		# iOS only offers to sign in once, when the game starts
		open_failed.emit("Sign in to Game Center in your device's settings first.")

func _poll() -> void:
	# Fails until the game's window is ready
	if not _asked_to_sign_in:
		_asked_to_sign_in = _plugin.authenticate() == OK
	while _plugin.get_pending_event_count() > 0:
		_handle_event(_plugin.pop_pending_event())

func _handle_event(event: Dictionary) -> void:
	var succeeded: bool = event["result"] == "ok"
	match event["type"]:
		"authentication":
			signed_in = succeeded
			if signed_in:
				_plugin.request_achievements()
		"achievements":
			if succeeded:
				_on_achievements_loaded(event["names"], event["progress"])

func _on_achievements_loaded(ids: PackedStringArray, percentages: PackedFloat32Array) -> void:
	var progress: Dictionary[String, int] = {}
	for i in ids.size():
		var achievement := AchievementLibrary.find(ids[i])
		if achievement:
			progress[achievement.id] = roundi(percentages[i] / 100.0 * achievement.goal)
	progress_loaded.emit(progress)
