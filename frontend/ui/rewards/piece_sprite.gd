class_name PieceSprite extends Node2D

## A piece drawn as a sprite. Every piece uses the same scale factor, so
## relative sizes match the board (a pawn is shorter than a queen), and stands
## on a shared baseline at y = row_height / 2. Sprites don't get GUI input, so
## whoever owns it checks taps with hit_test() and calls play_tap().

var piece_type: Piece.Type
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()
## On-screen size of the piece, for hit tests and layout
var size: Vector2
## Height of the row the piece stands in; the piece's bottom is at row_height / 2
var row_height: float

var _tap_tween: Tween

static func create(_piece_type: Piece.Type, pixel_scale: float, _row_height: float) -> PieceSprite:
	var piece := PieceSprite.new()
	piece.piece_type = _piece_type
	piece.row_height = _row_height
	var sprite := Sprite2D.new()
	var texture := PieceIcon.texture_for(_piece_type)
	var region_size := texture.get_size()
	if texture is AtlasTexture:
		# The piece textures add padding above the piece (for placing it on the
		# board), so draw only the piece's own region of the sprite sheet
		sprite.texture = texture.atlas
		sprite.region_enabled = true
		sprite.region_rect = texture.region
		region_size = texture.region.size
	else:
		sprite.texture = texture
	sprite.scale = Vector2.ONE * pixel_scale
	# The sprite is centred on the piece; shift it up so its bottom sits on the baseline
	piece.size = region_size * pixel_scale
	sprite.position.y = _row_height / 2.0 - piece.size.y / 2.0
	piece.add_child(sprite)
	return piece

## Whether a point in viewport coordinates (like an input event's position) is on the piece
func hit_test(viewport_pos: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * viewport_pos
	return Rect2(Vector2(-size.x / 2.0, row_height / 2.0 - size.y), size).has_point(local)

## A quick squeeze so the tap feels like it registered
func play_tap() -> void:
	if _tap_tween:
		_tap_tween.kill()
	_tap_tween = create_tween()
	_tap_tween.tween_property(self, "scale", Vector2.ONE * 0.85, 0.06)
	_tap_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _draw() -> void:
	if selected:
		var bar := Vector2(size.x * 0.6, 5.0)
		draw_rect(Rect2(Vector2(-bar.x / 2.0, row_height / 2.0 + 6.0), bar), Color(1.0, 0.85, 0.35))
