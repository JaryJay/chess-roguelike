class_name Reward extends RefCounted

## Something the player can pick between matches. Subclasses decide what it
## does; the reward screen only relies on the methods below.
##
## Applying a reward happens in two steps so the UI can show the result before
## it happens: roll_outcome() decides any randomness, then apply() uses that
## outcome.

enum Kind {
	## Changes the pieces in the player's army
	ARMY,
	## A permanent effect for the rest of the run (not implemented yet)
	RELIC,
}

var display_name: String
var description: String

func _init(_display_name: String, _description: String) -> void:
	display_name = _display_name
	description = _description

func get_kind() -> Kind:
	assert(false, "Not implemented")
	return Kind.ARMY

func is_applicable(_game_setup: GameSetup) -> bool:
	return true

## Every piece type this reward mentions, without duplicates, so the reward
## screen can show how each one moves.
func get_piece_types() -> Array[Piece.Type]:
	return []

## How many outcomes this reward can have. More than one means it is a gamble.
func get_outcome_count() -> int:
	return 1

## Picks which outcome happens. Pass the result to apply().
func roll_outcome() -> int:
	return 0

## Applies the given outcome. If outcome is -1, rolls one first.
func apply(_game_setup: GameSetup, _outcome: int = -1) -> void:
	assert(false, "Not implemented")
