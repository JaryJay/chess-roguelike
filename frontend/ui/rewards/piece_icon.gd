class_name PieceIcon extends TextureRect

signal pressed(icon: PieceIcon)

const GLOW_TEXTURE := preload("res://frontend/ui/rewards/piece_glow.tres")
## Glow size relative to the piece's height
const GLOW_SCALE := 1.3

var piece_type: Piece.Type
var selected: bool = false:
	set(value):
		selected = value
		_glow.visible = value

var _tap_tween: Tween
var _glow: TextureRect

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

	# Anchored past the icon's edges so it scales with it; drawn behind the piece
	var glow := TextureRect.new()
	glow.texture = GLOW_TEXTURE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glow.show_behind_parent = true
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := (GLOW_SCALE - 1.0) / 2.0
	glow.anchor_left = -margin
	glow.anchor_top = -margin
	glow.anchor_right = 1.0 + margin
	glow.anchor_bottom = 1.0 + margin
	glow.visible = false
	icon.add_child(glow)
	icon._glow = glow
	return icon

## In the color the player currently has
static func texture_for(_piece_type: Piece.Type) -> Texture2D:
	var color := "white" if Team.PLAYER.is_white() else "black"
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
