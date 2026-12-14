class_name PieceMoveAbility

enum CaptureMode {
	## Can move to empty squares and capture hostile pieces
	ALLOWED,
	## Can only move to empty squares
	NEVER,
	## Can only capture; cannot move to empty squares
	ONLY,
}

## Direction in board coordinates (already converted from the team-relative
## direction in pieces.json, where +y means "forward" for the owning team).
var dir: Vector2i
var dist: int
## Max distance on the piece's first move. Equal to `dist` unless overridden.
var first_move_dist: int
var capture_mode: CaptureMode

func _init(_dir: Vector2i, _dist: int, _first_move_dist: int = -1, _capture_mode := CaptureMode.ALLOWED) -> void:
	dir = _dir
	dist = _dist
	first_move_dist = _first_move_dist if _first_move_dist >= 0 else _dist
	capture_mode = _capture_mode

## Returns a copy of this ability with its direction mirrored vertically
func flipped_y() -> PieceMoveAbility:
	return PieceMoveAbility.new(Vector2i(dir.x, -dir.y), dist, first_move_dist, capture_mode)

## Whether the piece's first move uses a different distance from later moves
func has_first_move_bonus() -> bool:
	return first_move_dist != dist
