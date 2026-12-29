class_name AbstractAI

var last_evaluation: float = 0.0
## Set from another thread to make get_move() return early, with a move that shouldn't be used
var cancelled := false

func get_move(_board: Board) -> Move:
	assert(false, "get_move not implemented")
	return null
