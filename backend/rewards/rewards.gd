class_name Rewards

## - "swap": lose "remove_types", gain "add_types"
## - "gamble": a list of "possibilities", each with "remove_types",
##   "add_types" and a "weight"; one is picked at random
## Either can have "useless_with", the ID of a relic that stops it from being offered

const PATH_TO_REWARDS := "res://rewards.json"
const COUCH_BERSERKER_CHANCE := 0.5

static var rewards: Array[Reward] = []

static func load_rewards() -> void:
	var file := FileAccess.open(PATH_TO_REWARDS, FileAccess.READ)
	if file == null:
		push_error("Failed to open rewards.json")
		return

	var json := JSON.new()
	var error := json.parse(file.get_as_text())
	file.close()
	if error != OK:
		push_error("Failed to parse rewards.json: %s" % json.get_error_message())
		return

	rewards.clear()
	for data: Dictionary in json.data:
		var reward := _parse_reward(data)
		if reward != null:
			if data.has("useless_with"):
				reward.useless_with = RuleSet.Relics[data["useless_with"].to_upper()]
			rewards.append(reward)

static func pick(game_setup: GameSetup, count: int) -> Array[Reward]:
	var applicable: Array[Reward] = []
	for reward in rewards:
		if reward.is_applicable(game_setup) and not game_setup.relics & reward.useless_with:
			applicable.append(reward)
	applicable.shuffle()
	# No faction starts with a berserker, so the couch would often do nothing without some help
	if game_setup.relics & RuleSet.Relics.THERAPY_COUCH:
		var berserker := applicable.find_custom(func(r: Reward): return r.can_give(Piece.Type.BERSERKER))
		if berserker >= count and randf() < COUCH_BERSERKER_CHANCE:
			applicable.insert(randi() % count, applicable.pop_at(berserker))
	return applicable.slice(0, count)

static func _parse_reward(data: Dictionary) -> Reward:
	var display_name: String = data["display_name"]
	var description: String = data["description"]
	match data["type"]:
		"swap":
			var outcomes: Array[ArmyReward.Outcome] = [_parse_outcome(data)]
			return ArmyReward.new(display_name, description, outcomes)
		"gamble":
			var outcomes: Array[ArmyReward.Outcome] = []
			for possibility: Dictionary in data["possibilities"]:
				outcomes.append(_parse_outcome(possibility))
			return ArmyReward.new(display_name, description, outcomes)
	assert(false, "rewards.gd: Unknown reward type: " + str(data["type"]))
	return null

static func _parse_outcome(data: Dictionary) -> ArmyReward.Outcome:
	return ArmyReward.Outcome.new(
		_parse_piece_types(data.get("remove_types", [])),
		_parse_piece_types(data.get("add_types", [])),
		data.get("weight", 1.0),
	)

static func _parse_piece_types(names: Array) -> Array[Piece.Type]:
	var piece_types: Array[Piece.Type] = []
	for piece_name: String in names:
		assert(Piece.STRING_TO_TYPE.has(piece_name), "Unknown piece type '%s' in rewards.json" % piece_name)
		piece_types.append(Piece.STRING_TO_TYPE[piece_name])
	return piece_types
