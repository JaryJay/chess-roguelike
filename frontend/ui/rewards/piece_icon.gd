class_name PieceIcon extends TextureRect

## A tappable picture of a piece. Tapping reports the piece type so the
## reward screen can show how it moves. (The game is played on touch screens,
## so there is no hover state.)

signal pressed(piece_type: Piece.Type)

var piece_type: Piece.Type
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

var _tap_tween: Tween

static func create(_piece_type: Piece.Type, icon_size: Vector2) -> PieceIcon:
	var icon := PieceIcon.new()
	icon.piece_type = _piece_type
	icon.texture = texture_for(_piece_type)
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return icon

static func texture_for(_piece_type: Piece.Type) -> Texture2D:
	return load("res://frontend/pieces/textures/%s_white.tres" % Piece.TYPE_TO_STRING[_piece_type])

static func display_name_for(_piece_type: Piece.Type) -> String:
	return Piece.TYPE_TO_STRING[_piece_type].capitalize()

## Scale animations (tap feedback, popping into the army bar) pivot around the
## middle. The icon can already have its final size before _ready(), in which
## case no resize happens later, so set the pivot here as well.
func _ready() -> void:
	pivot_offset = size / 2.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size / 2.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_play_tap()
		pressed.emit(piece_type)
		accept_event()

func _draw() -> void:
	if selected:
		var bar_height := 5.0
		draw_rect(Rect2(size.x * 0.2, size.y - bar_height, size.x * 0.6, bar_height), Color(1.0, 0.85, 0.35))

## A quick squeeze so the tap feels like it registered
func _play_tap() -> void:
	if _tap_tween:
		_tap_tween.kill()
	_tap_tween = create_tween()
	_tap_tween.tween_property(self, "scale", Vector2.ONE * 0.85, 0.06)
	_tap_tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
