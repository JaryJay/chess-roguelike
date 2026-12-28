class_name PieceIcon extends TextureRect

signal pressed(icon: PieceIcon)

var piece_type: Piece.Type

var _tap_tween: Tween

static func create(_piece_type: Piece.Type, icon_size: Vector2) -> PieceIcon:
	var icon := PieceIcon.new()
	icon.piece_type = _piece_type
	icon.texture = texture_for(_piece_type)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon.pivot_offset_ratio = Vector2(0.5, 0.5)
	return icon

## White by default, since the player has no side outside of a fight
static func texture_for(_piece_type: Piece.Type, is_white: bool = true) -> Texture2D:
	var color := "white" if is_white else "black"
	return load("res://frontend/pieces/textures/%s_%s.tres" % [Piece.TYPE_TO_STRING[_piece_type], color])

static func display_name_for(_piece_type: Piece.Type) -> String:
	return Piece.TYPE_TO_STRING[_piece_type].capitalize()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_play_tap()
		pressed.emit(self)
		accept_event()

func _play_tap() -> void:
	if _tap_tween:
		_tap_tween.kill()
	_tap_tween = create_tween()
	_tap_tween.tween_property(self, "scale", Vector2.ONE * 0.85, 0.06)
	_tap_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
