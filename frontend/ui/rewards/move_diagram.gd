class_name MoveDiagram extends Control

## Same sprite as the move dot on the board
const DOT_TEXTURE := preload("res://frontend/ui/rewards/move_dot.tres")
const RING_TEXTURE := preload("res://assets/ui/markers/ring.png")
const CROSS_TEXTURE := preload("res://assets/ui/markers/cross.png")
const MOVE_AND_CAPTURE_COLOR := Color.WHITE
const MOVE_ONLY_COLOR := Color(0.45, 0.85, 1.0)
const CAPTURE_ONLY_COLOR := Color(1.0, 0.35, 0.3)
const FIRST_MOVE_ALPHA := 0.4

static var _pattern_cache: Dictionary[Piece.Type, MovePattern] = {}

var piece_type: Piece.Type = Piece.Type.UNSET
var pattern: MovePattern

@onready var _grid: GridContainer = $Grid
@onready var _piece: TextureRect = %Piece
@onready var _arrows: Node2D = $Arrows

func _ready() -> void:
	for i in _grid.get_child_count():
		var square := _grid.get_child(i) as ColorRect
		var is_light := (i % MovePattern.SIZE + i / MovePattern.SIZE) % 2 == 0
		square.color = TileNode.LIGHT_COLOR if is_light else TileNode.DARK_COLOR

static func get_pattern(_piece_type: Piece.Type) -> MovePattern:
	if not _pattern_cache.has(_piece_type):
		_pattern_cache[_piece_type] = MovePattern.compute(_piece_type)
	return _pattern_cache[_piece_type]

static func marker_color(flags: int) -> Color:
	var color := MOVE_AND_CAPTURE_COLOR
	if flags & MovePattern.MOVE == 0:
		color = CAPTURE_ONLY_COLOR
	elif flags & MovePattern.CAPTURE == 0:
		color = MOVE_ONLY_COLOR
	if flags & MovePattern.FIRST_MOVE_ONLY:
		color.a = FIRST_MOVE_ALPHA
	return color

static func marker_texture(flags: int) -> Texture2D:
	if flags & MovePattern.MOVE == 0:
		return CROSS_TEXTURE
	if flags & MovePattern.CAPTURE == 0:
		return RING_TEXTURE
	return DOT_TEXTURE

func set_piece(_piece_type: Piece.Type) -> void:
	piece_type = _piece_type
	pattern = get_pattern(_piece_type)

	# Drop the textures' board-placement margin so the piece fills its square
	var texture := PieceIcon.texture_for(_piece_type)
	if texture is AtlasTexture:
		texture = texture.duplicate()
		texture.margin = Rect2()
	_piece.texture = texture

	for y in MovePattern.SIZE:
		for x in MovePattern.SIZE:
			var marker := _grid.get_child(y * MovePattern.SIZE + x).get_node_or_null("Marker") as TextureRect
			if marker == null:
				continue
			var flags: int = pattern.squares.get(Vector2i(x, y) - MovePattern.CENTER, 0)
			marker.visible = flags != 0
			if flags != 0:
				marker.texture = marker_texture(flags)
				marker.modulate = marker_color(flags)

	for arrow: Node2D in _arrows.get_children():
		arrow.visible = false
	for dir in pattern.unbounded_dirs:
		var arrow := _arrows.get_node_or_null("Arrow_%d_%d" % [dir.x, dir.y]) as Node2D
		if arrow:
			arrow.visible = true
