class_name ArmyReward extends Reward

## Removes and adds pieces. A plain swap has one outcome; a gamble has several,
## and one of them is picked at random according to its weight.

class Outcome:
	var remove_types: Array[Piece.Type]
	var add_types: Array[Piece.Type]
	var weight: float

	func _init(_remove_types: Array[Piece.Type], _add_types: Array[Piece.Type], _weight: float = 1.0) -> void:
		remove_types = _remove_types
		add_types = _add_types
		weight = _weight

	## Whether the army has enough copies of every piece this outcome removes
	func is_applicable(game_setup: GameSetup) -> bool:
		var counts: Dictionary[Piece.Type, int] = {}
		for piece_type in game_setup.piece_types:
			counts[piece_type] = counts.get(piece_type, 0) + 1
		for piece_type in remove_types:
			if counts.get(piece_type, 0) == 0:
				return false
			counts[piece_type] -= 1
		return true

var outcomes: Array[Outcome]

func _init(_display_name: String, _description: String, _outcomes: Array[Outcome]) -> void:
	super(_display_name, _description)
	assert(not _outcomes.is_empty(), "ArmyReward '%s' needs at least one outcome" % _display_name)
	outcomes = _outcomes

func get_kind() -> Kind:
	return Kind.ARMY

func is_applicable(game_setup: GameSetup) -> bool:
	# Every outcome must be possible, whichever one gets rolled
	for outcome in outcomes:
		if not outcome.is_applicable(game_setup):
			return false
	return true

func get_piece_types() -> Array[Piece.Type]:
	var piece_types: Array[Piece.Type] = []
	for outcome in outcomes:
		for piece_type in outcome.remove_types + outcome.add_types:
			if not piece_types.has(piece_type):
				piece_types.append(piece_type)
	return piece_types

func get_outcome_count() -> int:
	return outcomes.size()

## Chance of the given outcome, from 0 to 1
func get_outcome_chance(index: int) -> float:
	var total_weight := 0.0
	for outcome in outcomes:
		total_weight += outcome.weight
	return outcomes[index].weight / total_weight

func roll_outcome() -> int:
	var total_weight := 0.0
	for outcome in outcomes:
		total_weight += outcome.weight
	var value := randf() * total_weight
	for i in outcomes.size():
		if value < outcomes[i].weight:
			return i
		value -= outcomes[i].weight
	return outcomes.size() - 1

func apply(game_setup: GameSetup, outcome: int = -1) -> void:
	if outcome == -1:
		outcome = roll_outcome()
	var chosen := outcomes[outcome]
	for piece_type in chosen.remove_types:
		game_setup.piece_types.erase(piece_type)
	game_setup.piece_types.append_array(chosen.add_types)
