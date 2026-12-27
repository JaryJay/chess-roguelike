class_name PieceSprite extends Node2D

var piece_type: Piece.Type
var selected: bool = false:
	set(value):
		selected = value
		_glow.visible = value
var size: Vector2
var row_height: float

var _tap_tween: Tween
var _glow: Sprite2D

static func create(_piece_type: Piece.Type, pixel_scale: float, _row_height: float) -> PieceSprite:
	var piece := PieceSprite.new()
	piece.piece_type = _piece_type
	piece.row_height = _row_height
	var sprite := Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var texture := PieceIcon.texture_for(_piece_type)
	var region_size := texture.get_size()
	if texture is AtlasTexture:
		# Skip the textures' board-placement margin
		sprite.texture = texture.atlas
		sprite.region_enabled = true
		sprite.region_rect = texture.region
		region_size = texture.region.size
	else:
		sprite.texture = texture
	sprite.scale = Vector2.ONE * pixel_scale
	piece.size = region_size * pixel_scale
	sprite.position.y = _row_height / 2.0 - piece.size.y / 2.0

	piece._glow = Sprite2D.new()
	piece._glow.texture = PieceIcon.GLOW_TEXTURE
	piece._glow.scale = Vector2.ONE * piece.size.y * PieceIcon.GLOW_SCALE / PieceIcon.GLOW_TEXTURE.get_height()
	piece._glow.position = sprite.position
	piece._glow.visible = false
	piece.add_child(piece._glow)
	piece.add_child(sprite)
	return piece

func hit_test(viewport_pos: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * viewport_pos
	return Rect2(Vector2(-size.x / 2.0, row_height / 2.0 - size.y), size).has_point(local)

func play_tap() -> void:
	if _tap_tween:
		_tap_tween.kill()
	_tap_tween = create_tween()
	_tap_tween.tween_property(self, "scale", Vector2.ONE * 0.85, 0.06)
	_tap_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

