class_name TileNode extends Node2D

const LIGHT_COLOR := Color("c7c5c3")
const DARK_COLOR := Color("2f3350")
const LIGHT_PROMOTION_REGION := Rect2(81, 765, 354, 354)
const DARK_PROMOTION_REGION := Rect2(441, 765, 354, 354)
# The middle of each promotion sprite, which is brighter than the board's own colors
const LIGHT_SPRITE_COLOR := Color("faf5f1")
const DARK_SPRITE_COLOR := Color("434a76")

const VARIANT_CHANCE := 0.5
const VARIANT_SHEET_PITCH := 335
# Inset from the tile's edges, so that mipmaps don't blend in the gaps between tiles
const VARIANT_REGION := Rect2(46, 46, 281, 281)
# The first two rows are special tiles. Each variant is a light tile with its dark twin to the right.
const VARIANT_FIRST_ROW := 2
const VARIANT_ROWS := 4
const VARIANTS_PER_ROW := 3
const LIGHT_VARIANT_COLOR := Color("faf4ed")
const DARK_VARIANT_COLOR := Color("333c65")

var _pos: Vector2i
var _base_square_color: Color
var _is_drag_hovered: bool = false
var _is_premove_highlighted: bool = false
var is_selected: bool = false
#var show_dot: bool = false

@onready var square: Polygon2D = $Square

@onready var dot: Sprite2D = $Dot
@onready var promotion_square: Sprite2D = $PromotionSquare
@onready var variant_square: Sprite2D = $VariantSquare

func init(new_pos: Vector2i) -> void:
	_pos = new_pos
	if _is_light():
		_base_square_color = LIGHT_COLOR
	else:
		_base_square_color = DARK_COLOR
	if randf() < VARIANT_CHANCE:
		_show_variant(randi() % (VARIANT_ROWS * VARIANTS_PER_ROW))
	_apply_square_color()
	name = "Tile_%v" % _pos
	$Label.text = "%s,%s" % [_pos.x, _pos.y]
	position = (Vector2(_pos) - Vector2.ONE * Config.max_board_size * 0.5) * 16

func _show_variant(variant: int) -> void:
	var column := variant % VARIANTS_PER_ROW * 2 + (0 if _is_light() else 1)
	var row := VARIANT_FIRST_ROW + variant / VARIANTS_PER_ROW
	variant_square.region_rect = VARIANT_REGION
	variant_square.region_rect.position += Vector2(column, row) * VARIANT_SHEET_PITCH
	variant_square.show()

func set_is_promotion_tile(new_val: bool) -> void:
	promotion_square.visible = new_val
	if new_val:
		variant_square.hide()
	promotion_square.region_rect = LIGHT_PROMOTION_REGION if _is_light() else DARK_PROMOTION_REGION
	_apply_square_color()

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

func set_show_dot(new_val: bool) -> void:
	dot.visible = new_val

func set_show_premove(new_val: bool) -> void:
	_is_premove_highlighted = new_val
	_apply_square_color()

func set_show_drag_hover(new_val: bool) -> void:
	_is_drag_hovered = new_val
	_apply_square_color()

func _apply_square_color() -> void:
	if _is_drag_hovered:
		square.color = _base_square_color.lerp(Color(0.9, 0.85, 0.4), 0.45)
	elif _is_premove_highlighted:
		square.color = _base_square_color.lerp(Color(0.4, 0.6, 0.9), 0.35)
	else:
		square.color = _base_square_color
	# Blend the sprite in with the squares around it, highlights included
	promotion_square.self_modulate = square.color / (LIGHT_SPRITE_COLOR if _is_light() else DARK_SPRITE_COLOR)
	variant_square.self_modulate = square.color / (LIGHT_VARIANT_COLOR if _is_light() else DARK_VARIANT_COLOR)
