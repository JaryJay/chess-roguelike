class_name RelicLibrary

const PATH_TO_RELICS := "res://relics.json"

static var relics: Array[Relic] = []

static func load_relics() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH_TO_RELICS))
	if not data is Array:
		push_error("Failed to load relics.json")
		return
	relics.clear()
	for entry: Dictionary in data:
		var relic := Relic.new(entry["display_name"], entry["description"])
		relic.id = entry["id"]
		assert(RuleSet.Relics.has(relic.id.to_upper()), "Unknown relic '%s' in relics.json" % relic.id)
		relic.flag = RuleSet.Relics[relic.id.to_upper()]
		for piece_name: String in entry.get("needs_any", []):
			relic.needs_any.append(Piece.STRING_TO_TYPE[piece_name])
		relics.append(relic)

static func from_flags(flags: int) -> Array[Relic]:
	return relics.filter(func(r: Relic): return flags & r.flag)

## Always includes a relic that suits any army, if there is one left
static func pick(game_setup: GameSetup, count: int) -> Array[Reward]:
	var available := relics.filter(func(r: Relic): return r.is_applicable(game_setup))
	# There are too few upgrades left after the second boss to make this worth it
	if game_setup.boss_index > 0:
		available = available.filter(func(r: Relic): return r.flag != RuleSet.Relics.FOUR_LEAF_CLOVER)
	available.shuffle()
	var suits_any := available.find_custom(func(r: Relic): return r.needs_any.is_empty())
	if suits_any >= count:
		available.insert(randi() % count, available.pop_at(suits_any))
	var picked: Array[Reward] = []
	picked.assign(available.slice(0, count))
	return picked
