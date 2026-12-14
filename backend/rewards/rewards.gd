class_name Rewards

## Loads every reward from rewards.json and picks which ones to offer.
##
## Each entry has a "type". To add a new kind of reward, write a Reward
## subclass and add a case for its type in _parse_reward().
##
## - "swap": lose "remove_types", gain "add_types"
## - "gamble": a list of "possibilities", each with "remove_types",
##   "add_types" and a "weight"; one is picked at random

const PATH_TO_REWARDS := "res://rewards.json"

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
			rewards.append(reward)

## Picks up to `count` different rewards that apply to the game setup. Returns
## fewer if not enough apply.
static func pick(game_setup: GameSetup, count: int) -> Array[Reward]:
	var applicable: Array[Reward] = []
	for reward in rewards:
		if reward.is_applicable(game_setup):
			applicable.append(reward)
	applicable.shuffle()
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
