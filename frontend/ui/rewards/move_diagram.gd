class_name MoveDiagram extends Control

const MOVE_OR_CAPTURE_TEXTURE := preload("res://frontend/ui/markers/move_or_capture.tres")
const MOVE_TEXTURE := preload("res://frontend/ui/markers/move.tres")
const SPECIAL_TEXTURE := preload("res://frontend/ui/markers/star.tres")
const PROMOTION_TEXTURE := preload("res://assets/ui/markers/promotion.svg")
const CAPTURE_MARKER := preload("res://frontend/ui/markers/capture_marker.tscn")
## Same proportions as on the board, where a tile is 16 wide and the markers are scaled by 0.065
const CAPTURE_MARKER_SIZE := CaptureMarker.SIZE * 0.065 * 48.0 / 16.0
const FIRST_MOVE_ALPHA := 0.4

static var _patterns: Dictionary[Array, MovePattern] = {}

var piece_type: Piece.Type = Piece.Type.UNSET
var pattern: MovePattern
var _reveal_tween: Tween
## The diamonds on the far row, for pieces that promote
var _promotion_marks: Array[TextureRect] = []

@onready var _grid: GridContainer = $Grid
@onready var _piece: TextureRect = %Piece
@onready var _puppet: TextureRect = %Puppet
@onready var _arrows: Node2D = $Arrows

func _ready() -> void:
	for i in _grid.get_child_count():
		var square := _grid.get_child(i) as ColorRect
		var is_light := (i % MovePattern.SIZE + i / MovePattern.SIZE) % 2 == 0
		square.color = TileNode.LIGHT_COLOR if is_light else TileNode.DARK_COLOR

static func get_pattern(_piece_type: Piece.Type, team: Team = Team.PLAYER, rules: RuleSet = RuleSet.standard()) -> MovePattern:
	var key := [_piece_type, team.is_player(), rules.relics]
	if not _patterns.has(key):
		_patterns[key] = MovePattern.compute(_piece_type, team, rules)
	return _patterns[key]

static func apply_marker(marker: TextureRect, flags: int, marker_size: Vector2, capture_size: float) -> void:
	for child in marker.get_children():
		child.queue_free()
	marker.modulate.a = FIRST_MOVE_ALPHA if flags & MovePattern.FIRST_MOVE_ONLY else 1.0
	if flags & MovePattern.SPECIAL:
		marker.texture = SPECIAL_TEXTURE
		return
	if flags & MovePattern.MOVE:
		marker.texture = MOVE_OR_CAPTURE_TEXTURE if flags & MovePattern.CAPTURE else MOVE_TEXTURE
		return
	marker.texture = null
	var capture_marker: CaptureMarker = CAPTURE_MARKER.instantiate()
	capture_marker.position = marker_size / 2.0
	capture_marker.scale = Vector2.ONE * capture_size / CaptureMarker.SIZE
	marker.add_child(capture_marker)

func set_piece(_piece_type: Piece.Type, team: Team = Team.PLAYER, is_white: bool = true, rules: RuleSet = RuleSet.standard()) -> void:
	piece_type = _piece_type
	pattern = get_pattern(_piece_type, team, rules)

	_show_piece(_piece, _piece_type, is_white)
	_puppet.visible = pattern.puppets
	if pattern.puppets:
		_show_piece(_puppet, MovePattern.PUPPET_TYPE, not is_white)

	for y in MovePattern.SIZE:
		for x in MovePattern.SIZE:
			var marker := _grid.get_child(y * MovePattern.SIZE + x).get_node_or_null("Marker") as TextureRect
			if marker == null:
				continue
			var flags := _get_flags(Vector2i(x, y) - MovePattern.CENTER)
			marker.visible = flags != 0
			if flags != 0:
				apply_marker(marker, flags, marker.size, CAPTURE_MARKER_SIZE)

	_show_promotion_row(team)

	for arrow: Node2D in _arrows.get_children():
		arrow.visible = false
	for dir in pattern.unbounded_dirs:
		var arrow := _arrows.get_node_or_null("Arrow_%d_%d" % [dir.x, dir.y]) as Node2D
		if arrow:
			arrow.visible = true

func _show_promotion_row(team: Team) -> void:
	for mark in _promotion_marks:
		mark.queue_free()
	_promotion_marks.clear()
	if not pattern.promotes:
		return
	var y := 0 if team.is_player() else MovePattern.SIZE - 1
	for x in MovePattern.SIZE:
		var mark := TextureRect.new()
		mark.texture = PROMOTION_TEXTURE
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		mark.modulate = TileNode.LIT_LIGHT_PROMOTION_COLOR if (x + y) % 2 == 0 else TileNode.LIT_DARK_PROMOTION_COLOR
		var square := _grid.get_child(y * MovePattern.SIZE + x)
		square.add_child(mark)
		# Below the move markers
		square.move_child(mark, 0)
		_promotion_marks.append(mark)

func _get_flags(offset: Vector2i) -> int:
	if pattern.puppets and offset == MovePattern.PUPPET_OFFSET:
		return 0
	return MovePattern.SPECIAL if offset in pattern.puppet_squares else pattern.squares.get(offset, 0)

func _show_piece(rect: TextureRect, type: Piece.Type, is_white: bool) -> void:
	# Drop the textures' board-placement margin so the piece fills its square
	var texture := PieceIcon.texture_for(type)
	if texture is AtlasTexture:
		texture = texture.duplicate()
		texture.margin = Rect2()
	rect.texture = texture
	rect.material = PieceSprite2D.material_for(is_white)

## Pops the markers in, spreading out from the piece
func reveal_markers(delay: float) -> void:
	if _reveal_tween:
		_reveal_tween.kill()
	_reveal_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for offset: Vector2i in pattern.squares.keys() + pattern.puppet_squares:
		var square := offset + MovePattern.CENTER
		var marker := _grid.get_child(square.y * MovePattern.SIZE + square.x).get_node("Marker") as TextureRect
		marker.pivot_offset_ratio = Vector2(0.5, 0.5)
		marker.scale = Vector2.ZERO
		_reveal_tween.tween_property(marker, "scale", Vector2.ONE, 0.25).set_delay(delay + offset.length() * 0.05)
	for mark in _promotion_marks:
		mark.pivot_offset_ratio = Vector2(0.5, 0.5)
		mark.scale = Vector2.ZERO
		_reveal_tween.tween_property(mark, "scale", Vector2.ONE, 0.25).set_delay(delay + 0.2)
	_arrows.modulate.a = 0.0
	_reveal_tween.tween_property(_arrows, "modulate:a", 1.0, 0.2).set_delay(delay + MovePattern.CENTER.x * 0.07)
