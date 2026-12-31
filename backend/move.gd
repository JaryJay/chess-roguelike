class_name Move

const CHECK := 2**1
const CAPTURE := 2**2
const CASTLE_LEFT := 2**3
const CASTLE_RIGHT := 2**4
const EN_PASSANT := 2**5
## The piece at `from` is an enemy, moved by a puppeteer next to it
const PUPPET := 2**6

var from: Vector2i
var to: Vector2i
## Can represent different things based on what piece is being moved
var info: int
var promo_info: Piece.Type

func _init(_from: Vector2i, _to: Vector2i, _info := 0, _promo_info := Piece.Type.UNSET) -> void:
	from = _from
	to = _to
	info = _info
	promo_info = _promo_info

func is_check() -> bool:
	return info & CHECK != 0

func is_capture() -> bool:
	return info & CAPTURE != 0

## An en passant capture lands on an empty square; the captured pawn sits beside
## the destination (same file as `to`, same rank as `from`).
func is_en_passant() -> bool:
	return info & EN_PASSANT != 0

func is_puppet() -> bool:
	return info & PUPPET != 0

func is_castle() -> bool:
	assert(
		!(info & CASTLE_LEFT != 0 and info & CASTLE_RIGHT != 0),
		"You can't castle in two directions at once"
	)
	return info & (CASTLE_LEFT | CASTLE_RIGHT) != 0

func is_promotion() -> bool:
	return promo_info != Piece.Type.UNSET

func get_promotion_type() -> Piece.Type:
	assert(is_promotion(), "Must be a promotion")
	return promo_info

func _to_string() -> String:
	var info_strings: PackedStringArray = []
	if is_check():
		info_strings.append("CHECK")
	if is_capture():
		info_strings.append("CAPTURE")
	if is_en_passant():
		info_strings.append("EN_PASSANT")
	if is_castle():
		info_strings.append("CASTLE")
	if is_puppet():
		info_strings.append("PUPPET")
	if is_promotion():
		info_strings.append("PROMOTION")
	return "Move(%.v -> %.v, %s)" % [from, to, " | ".join(info_strings)]