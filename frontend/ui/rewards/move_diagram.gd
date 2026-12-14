@tool
class_name MoveDiagram extends Control

## Draws a small board with one piece in the middle and a marker on every
## square it can move to or capture on (see MovePattern).
##
## Until a piece is set (for example in the editor, where this runs as a tool
## script) it draws a sample knight, so scenes using it look right when edited.

const LIGHT_SQUARE := Color(0.82, 0.78, 0.7, 0.9)
const DARK_SQUARE := Color(0.55, 0.49, 0.43, 0.9)
const MOVE_AND_CAPTURE_COLOR := Color(1.0, 0.82, 0.3)
const MOVE_ONLY_COLOR := Color(0.45, 0.85, 1.0)
const CAPTURE_ONLY_COLOR := Color(1.0, 0.35, 0.3)
const ARROW_COLOR := Color(1.0, 0.82, 0.3, 0.8)
## Markers for first-move-only squares are drawn at this opacity
const FIRST_MOVE_ALPHA := 0.4
const PLACEHOLDER_TEXTURE := preload("res://frontend/pieces/textures/knight_white.tres")
const PLACEHOLDER_SQUARES: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2),
	Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2),
]

static var _pattern_cache: Dictionary[Piece.Type, MovePattern] = {}

var piece_type: Piece.Type = Piece.Type.UNSET
var pattern: MovePattern

static func get_pattern(_piece_type: Piece.Type) -> MovePattern:
	if not _pattern_cache.has(_piece_type):
		_pattern_cache[_piece_type] = MovePattern.compute(_piece_type)
	return _pattern_cache[_piece_type]

func set_piece(_piece_type: Piece.Type) -> void:
	piece_type = _piece_type
	pattern = get_pattern(_piece_type)
	queue_redraw()

## Draws one marker. Shape and colour depend on the MovePattern flags, so the
## legend can use the same function.
static func draw_marker(canvas: CanvasItem, center: Vector2, radius: float, flags: int) -> void:
	var alpha := FIRST_MOVE_ALPHA if flags & MovePattern.FIRST_MOVE_ONLY else 1.0
	var can_move := flags & MovePattern.MOVE != 0
	var can_capture := flags & MovePattern.CAPTURE != 0
	if can_move and can_capture:
		canvas.draw_circle(center, radius, Color(MOVE_AND_CAPTURE_COLOR, alpha))
	elif can_move:
		canvas.draw_circle(center, radius * 0.85, Color(MOVE_ONLY_COLOR, alpha), false, radius * 0.35)
	elif can_capture:
		var r := radius * 0.8
		var width := radius * 0.4
		var color := Color(CAPTURE_ONLY_COLOR, alpha)
		canvas.draw_line(center + Vector2(-r, -r), center + Vector2(r, r), color, width)
		canvas.draw_line(center + Vector2(-r, r), center + Vector2(r, -r), color, width)

## Draws the piece inside `rect` without stretching it. The piece textures are
## AtlasTextures with extra margin above and below for placing them on the
## board, so only the sprite's own region is drawn here.
func _draw_piece(rect: Rect2, texture: Texture2D) -> void:
	var source := Rect2(Vector2.ZERO, texture.get_size())
	if texture is AtlasTexture:
		source = texture.region
		texture = texture.atlas
	var fit := minf(rect.size.x / source.size.x, rect.size.y / source.size.y)
	var draw_size := source.size * fit
	draw_texture_rect_region(texture, Rect2(rect.get_center() - draw_size / 2.0, draw_size), source)

func _draw() -> void:
	var grid := MovePattern.SIZE
	# Leave half a square around the grid for the "keeps going" arrows
	var cell: float = minf(size.x, size.y) / (grid + 1)
	var origin := (size - Vector2.ONE * cell * grid) / 2.0

	for y in grid:
		for x in grid:
			var color := LIGHT_SQUARE if (x + y) % 2 == 0 else DARK_SQUARE
			draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2.ONE * cell), color)

	var center_cell := Vector2(MovePattern.CENTER)
	var piece_rect := Rect2(origin + center_cell * cell, Vector2.ONE * cell).grow(-cell * 0.08)

	if pattern == null:
		_draw_piece(piece_rect, PLACEHOLDER_TEXTURE)
		for offset in PLACEHOLDER_SQUARES:
			var square_center := origin + (center_cell + Vector2(offset) + Vector2.ONE * 0.5) * cell
			draw_marker(self, square_center, cell * 0.22, MovePattern.MOVE | MovePattern.CAPTURE)
		return

	_draw_piece(piece_rect, PieceIcon.texture_for(piece_type))
	for offset in pattern.squares:
		var square_center := origin + (center_cell + Vector2(offset) + Vector2.ONE * 0.5) * cell
		draw_marker(self, square_center, cell * 0.22, pattern.squares[offset])

	# Arrows past the edge for lines with no distance limit
	var grid_center := origin + Vector2.ONE * cell * grid / 2.0
	for dir in pattern.unbounded_dirs:
		var dir_f := Vector2(dir)
		# Edge of the grid along this direction, then a little further out
		var edge := grid_center + dir_f * cell * (grid / 2.0)
		var tip := edge + dir_f.normalized() * cell * 0.45
		var back := tip - dir_f.normalized() * cell * 0.3
		var side := dir_f.normalized().orthogonal() * cell * 0.16
		draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), ARROW_COLOR)
