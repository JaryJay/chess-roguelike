class_name TileNode extends Node2D

## In world units
const SIZE := 16.0
const LIGHT_COLOR := Color("c7c5c3")
const DARK_COLOR := Color("2f3350")

const VARIANT_CHANCE := 0.5
# The average colors of the tile sprites
const LIGHT_TILE_COLOR := Color("faf4ed")
const DARK_TILE_COLOR := Color("333c65")

const LIGHT_PROMOTION_COLOR := Color("8d8782")
const DARK_PROMOTION_COLOR := Color("7f88b5")
const LIT_LIGHT_PROMOTION_COLOR := Color("c27a0e")
const LIT_DARK_PROMOTION_COLOR := Color("ffcb4d")

const LAST_MOVE_COLOR := Color("e8962e")

@export var light_texture: Texture2D
@export var light_variants: Array[Texture2D]
@export var dark_texture: Texture2D
@export var dark_variants: Array[Texture2D]
@export var light_ledge_texture: Texture2D
@export var dark_ledge_texture: Texture2D

var _pos: Vector2i
var _base_square_color: Color
var _is_drag_hovered: bool = false
var _is_premove_highlighted: bool = false
var _is_last_move: bool = false
var is_selected: bool = false
var _pulse_tween: Tween = null
var _promotion_color_tween: Tween = null
var _is_promotion_lit: bool = false

@onready var square: Sprite2D = $Square
@onready var _ledge: Sprite2D = $Ledge
@onready var _promotion_mark: Sprite2D = $PromotionMark
@onready var _promotion_mark_scale := _promotion_mark.scale

@onready var _move_marker: Sprite2D = $MoveMarker
@onready var _capture_marker: CaptureMarker = $CaptureMarker
@onready var _special_marker: Sprite2D = $SpecialMarker
@onready var _special_target_marker: Sprite2D = $SpecialTargetMarker

func init(new_pos: Vector2i) -> void:
	_pos = new_pos
	if _is_light():
		_base_square_color = LIGHT_COLOR
	else:
		_base_square_color = DARK_COLOR
	if randf() < VARIANT_CHANCE:
		square.texture = (light_variants if _is_light() else dark_variants).pick_random()
	else:
		square.texture = light_texture if _is_light() else dark_texture
	_apply_square_color()
	name = "Tile_%v" % _pos
	$Label.text = "%s,%s" % [_pos.x, _pos.y]
	position = (Vector2(_pos) - Vector2.ONE * Config.max_board_size * 0.5) * SIZE

func show_as_promotion_tile() -> void:
	set_promotion_tile(true)

func set_promotion_tile(is_promotion: bool) -> void:
	_promotion_mark.visible = is_promotion
	if is_promotion:
		square.texture = light_texture if _is_light() else dark_texture
		_promotion_mark.modulate = _get_promotion_color()

## The glow around the board
func hide_aura() -> void:
	$Aura.hide()

func _get_promotion_color() -> Color:
	if _is_promotion_lit or _pulse_tween:
		return LIT_LIGHT_PROMOTION_COLOR if _is_light() else LIT_DARK_PROMOTION_COLOR
	return LIGHT_PROMOTION_COLOR if _is_light() else DARK_PROMOTION_COLOR

func _fade_promotion_color() -> void:
	if _promotion_color_tween:
		_promotion_color_tween.kill()
	_promotion_color_tween = create_tween()
	_promotion_color_tween.tween_property(_promotion_mark, "modulate", _get_promotion_color(), 0.15)

func is_promotion_lit() -> bool:
	return _is_promotion_lit

## Turns the diamond gold
func set_promotion_lit(is_lit: bool) -> void:
	if is_lit == _is_promotion_lit:
		return
	_is_promotion_lit = is_lit
	_fade_promotion_color()

func is_shown_as_promotion_tile() -> bool:
	return _promotion_mark.visible

## Draws attention to the diamond, in gold, while a hint is talking about it
func set_promotion_pulse(is_pulsing: bool) -> void:
	if _pulse_tween:
		_pulse_tween.kill()
		_pulse_tween = null
		_promotion_mark.scale = _promotion_mark_scale
		_fade_promotion_color()
	if not is_pulsing or not is_shown_as_promotion_tile():
		return
	_pulse_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_property(_promotion_mark, "scale", _promotion_mark_scale * 0.75, 0.6)
	_pulse_tween.tween_property(_promotion_mark, "scale", _promotion_mark_scale, 0.6)
	_fade_promotion_color()

## The front face of the tile, for when there is no tile below to cover it
func show_ledge() -> void:
	_ledge.texture = light_ledge_texture if _is_light() else dark_ledge_texture
	_ledge.show()

func _is_light() -> bool:
	return (_pos.x + _pos.y) % 2 == 0

func animate_flash(intensity: float = 1.2, duration: float = 0.4, delay: float = 0.0) -> void:
	# Because darker squares are less visible, we need to make them flash brighter
	if (_pos.x + _pos.y) % 2 == 1:
		intensity *= 1.1
	
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CIRC)
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(self, "modulate", Color(intensity, intensity, intensity, 1), duration * 0.5)
	tw.tween_property(self, "modulate", Color.WHITE, duration * 0.5)

func pos() -> Vector2i:
	return _pos

func set_selected(new_selected: bool) -> void:
	is_selected = new_selected

func show_marker(is_capture: bool) -> void:
	_move_marker.visible = not is_capture
	_capture_marker.visible = is_capture

func show_special_marker() -> void:
	_special_marker.show()

## Sits in the corner, so that it doesn't cover the piece on this tile
func show_special_target_marker() -> void:
	_special_target_marker.show()

func hide_marker() -> void:
	_special_marker.hide()
	_special_target_marker.hide()
	_move_marker.hide()
	_capture_marker.hide()

func set_show_premove(new_val: bool) -> void:
	_is_premove_highlighted = new_val
	_apply_square_color()

func set_show_last_move(new_val: bool) -> void:
	_is_last_move = new_val
	_apply_square_color()

func set_show_drag_hover(new_val: bool) -> void:
	_is_drag_hovered = new_val
	_apply_square_color()

func _apply_square_color() -> void:
	var color := _base_square_color
	if _is_drag_hovered:
		color = _base_square_color.lerp(Color(0.9, 0.85, 0.4), 0.45)
	elif _is_premove_highlighted:
		color = _base_square_color.lerp(Color(0.4, 0.6, 0.9), 0.35)
	elif _is_last_move:
		color = _base_square_color.lerp(LAST_MOVE_COLOR, 0.5)
	# The sprites are brighter than the board, so tint them to match
	square.self_modulate = color / (LIGHT_TILE_COLOR if _is_light() else DARK_TILE_COLOR)
