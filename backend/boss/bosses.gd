class_name Bosses

const PATH := "res://data/bosses.json"

class BossData:
	var id: String
	var name: String
	var avatar: String
	## Matches the avatar's colours
	var is_white: bool
	## Applied to the difficulty's own randomness, so lower plays better
	var eval_randomness_multiplier: float
	var enemy_credits_multiplier: float
	var dialogue: Dictionary

static var _bosses: Array[BossData] = []
static var loaded: bool = false

static func load_bosses() -> void:
	assert(!loaded, "Bosses already loaded!")
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_error("Failed to open bosses.json")
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error("Failed to parse bosses.json: %s" % json.get_error_message())
		file.close()
		return
	file.close()
	_bosses.clear()
	for entry: Dictionary in json.data:
		var bd := BossData.new()
		bd.id = entry["id"]
		bd.name = entry["name"]
		bd.avatar = entry.get("avatar", "res://frontend/boss/warden_avatar.tscn")
		bd.is_white = entry["is_white"]
		bd.eval_randomness_multiplier = entry["eval_randomness_multiplier"]
		bd.enemy_credits_multiplier = entry["enemy_credits_multiplier"]
		bd.dialogue = entry["dialogue"]
		_bosses.append(bd)
	loaded = true
	print("Bosses loaded (%d)" % _bosses.size())

static func get_boss(index: int) -> BossData:
	assert(loaded, "Bosses not loaded!")
	return _bosses[index % _bosses.size()]

static func count() -> int:
	return _bosses.size()
