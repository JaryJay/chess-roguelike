class_name PieceRules

const PATH_TO_PIECES := "res://pieces.json"

const CAPTURE_MODES: Dictionary[String, PieceMoveAbility.CaptureMode] = {
	"allowed": PieceMoveAbility.CaptureMode.ALLOWED,
	"never": PieceMoveAbility.CaptureMode.NEVER,
	"only": PieceMoveAbility.CaptureMode.ONLY,
}

static var piece_type_to_rules: Dictionary[Piece.Type, PieceRule] = {}

## Loads and parses the pieces from the JSON file.
##
## Move directions in pieces.json are team-relative: [x, y] where +x is right
## and +y is FORWARD for whichever team owns the piece. For example [0, 1] is
## "one step forward" and [1, 1] is "diagonally forward-right".
##
## Optional per-move fields:
## - "dist": max squares along the ray (default: unlimited)
## - "first_move_dist": max squares on the piece's first move (default: dist)
## - "capture": "allowed" (default), "never" (move only) or "only" (capture only)
static func load_pieces() -> void:
	var file := FileAccess.open(PATH_TO_PIECES, FileAccess.READ)
	if file == null:
		push_error("Failed to open pieces.json")
		return
		
	var json_text := file.get_as_text()
	file.close()
	
	var json := JSON.new()
	var error := json.parse(json_text)
	if error != OK:
		push_error("Failed to parse pieces.json")
		return
		
	var pieces = json.data as Dictionary

	for piece_type: String in pieces:
		var credit_cost: int = pieces[piece_type]["credit_cost"]
		var tags: Array[String] = []
		if pieces[piece_type].has("tags"):
			for tag: String in pieces[piece_type]["tags"]:
				tags.append(tag)
		var moves: Array[PieceMoveAbility] = []
		if pieces[piece_type].has("moves"):	
			for move in pieces[piece_type]["moves"]:
				var dir_array: Array = move["dir"]
				var dir := Vector2i(dir_array[0], dir_array[1])
				var dist: int = move["dist"] if move.has("dist") else 0x7FFFFFFF
				var first_move_dist: int = move["first_move_dist"] if move.has("first_move_dist") else dist
				var capture_str: String = move["capture"] if move.has("capture") else "allowed"
				assert(CAPTURE_MODES.has(capture_str), "Unknown capture mode '%s' for %s" % [capture_str, piece_type])
				moves.append(PieceMoveAbility.new(dir, dist, first_move_dist, CAPTURE_MODES[capture_str]))
		
		assert(Piece.STRING_TO_TYPE.has(piece_type), "Unknown piece type '%s' in pieces.json" % piece_type)
		piece_type_to_rules[Piece.STRING_TO_TYPE[piece_type]] = PieceRule.new(tags, moves, credit_cost, pieces[piece_type].get("frequency", 1.0))

static func get_rule(piece_type: Piece.Type) -> PieceRule:
	return piece_type_to_rules[piece_type]

## For showing armies: the king, then the most expensive pieces first
static func is_shown_before(a: Piece.Type, b: Piece.Type) -> bool:
	if a == Piece.Type.KING or b == Piece.Type.KING:
		return a == Piece.Type.KING and b != Piece.Type.KING
	var cost_a := get_rule(a).credit_cost
	var cost_b := get_rule(b).credit_cost
	return cost_a > cost_b if cost_a != cost_b else a < b
