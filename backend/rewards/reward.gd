class_name Reward extends RefCounted

## roll_outcome() is separate from apply() so the UI can show a gamble's result first.

enum Kind {
	ARMY,
	RELIC,
}

var display_name: String
var description: String
## RuleSet.Relics flags that make this reward pointless
var useless_with: int = 0

func _init(_display_name: String, _description: String) -> void:
	display_name = _display_name
	description = _description

func get_kind() -> Kind:
	assert(false, "Not implemented")
	return Kind.ARMY

func is_applicable(_game_setup: GameSetup) -> bool:
	return true

func get_piece_types() -> Array[Piece.Type]:
	return []

func can_give(_piece_type: Piece.Type) -> bool:
	return false

## How often this is offered, relative to a normal reward at 1
func get_frequency() -> float:
	return 1.0

func get_outcome_count() -> int:
	return 1

func roll_outcome() -> int:
	return 0

## Applies the given outcome. If outcome is -1, rolls one first.
func apply(_game_setup: GameSetup, _outcome: int = -1) -> void:
	assert(false, "Not implemented")
