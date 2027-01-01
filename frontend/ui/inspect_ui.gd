class_name InspectUI extends CanvasLayer

const LEGEND_ENTRIES: Array = [
	[MovePattern.MOVE | MovePattern.CAPTURE, "Moves or captures"],
	[MovePattern.MOVE, "Moves only (can't capture)"],
	[MovePattern.CAPTURE, "Captures only"],
]
const PROMOTION_TEXT := "Gold diamond: promotes here"
const PROMOTION_NOTES := "Becomes a queen, rook, bishop or knight\nwhen it reaches a gold diamond."
const PROMOTION_TILE_NOTES := "%s pawns and berolinas become a queen,\nrook, bishop or knight when they get here."
const PLAIN_TILE_NOTES := "Just an ordinary tile.\nPawns and berolinas promote on diamonds."
## How many times bigger a tile is than on the board
const TILE_SCALE := 26.0
const FIRST_MOVE_TEXT := "Faded: first move only"
const PUPPET_TEXT := "Moves a neighboring enemy (not kings)"
const PUPPET_NOTES := "Enemies it moves get distracted:\nthey can't move on their next turn."
## Size the stage is laid out for; it scales to fit the screen
const STAGE_SIZE := Vector2(1560, 1000)
const PIECE_SCALE := 1.575
## The king is too tall for PIECE_SCALE
const MAX_PIECE_HEIGHT := 600.0
const SWATCH_SIZE := Vector2(30, 30)

@onready var _blur: ColorRect = $Blur
@onready var _stage: Node2D = $Stage
@onready var _pedestal: Node2D = %Pedestal
@onready var _piece_sprite: Sprite2D = %PieceSprite
@onready var _text: Control = %Text
@onready var _name_label: Label = %NameLabel
@onready var _notes_label: Label = %NotesLabel
@onready var _moves: Control = %Moves
@onready var _diagram: MoveDiagram = %MoveDiagram
@onready var _legend: VBoxContainer = %Legend
@onready var _close_hint: Label = $CloseHint

var shown_type: Piece.Type = Piece.Type.UNSET
var is_open: bool = false
var is_showing_tile: bool = false
var _tile: TileNode = null

var _tween: Tween
@onready var _moves_x: float = _moves.position.x
@onready var _text_y: float = _text.position.y
@onready var _text_x: float = _text.position.x
@onready var _pedestal_x: float = _pedestal.position.x

func _ready() -> void:
	hide()
	_blur.resized.connect(_fit_stage)
	_fit_stage()

func _fit_stage() -> void:
	_stage.position = _blur.size / 2.0
	var fit := _blur.size / STAGE_SIZE
	_stage.scale = Vector2.ONE * minf(fit.x, fit.y)

# Presses are caught here rather than by a Control because the army bar also listens in _input.
# Releases pass through, or the piece that was tapped to get here would never see its own.
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	var button := event as InputEventMouseButton
	var is_press := button and button.pressed
	var is_back := event.is_action_pressed("open_settings")
	if is_press or is_back:
		get_viewport().set_input_as_handled()
	# Scrolling arrives as presses of the wheel buttons
	if is_back or (is_press and button.button_index == MOUSE_BUTTON_LEFT):
		close()

func open(piece_type: Piece.Type, team: Team = Team.PLAYER, is_white: bool = true, rules: RuleSet = RuleSet.standard()) -> void:
	shown_type = piece_type
	_set_showing_tile(false)
	if piece_type not in Piece.NORMAL_CHESS_TYPES:
		Settings.save_inspected_piece(Piece.TYPE_TO_STRING[piece_type])
	if PieceRules.get_rule(piece_type).can_promote:
		Settings.save_knows_promotion()
	_show_piece(piece_type, is_white)
	_diagram.set_piece(piece_type, team, is_white, rules)
	_show_notes(_diagram.pattern)
	_build_legend(_diagram.pattern)
	_open()

## `promoting_team` is the one whose pawns promote on this tile, if any
func open_tile(tile: TileNode, promoting_team: Team) -> void:
	shown_type = Piece.Type.UNSET
	_set_showing_tile(true)
	_tile = TileNodes.tile_node_scene.instantiate()
	_pedestal.add_child(_tile)
	# BoardNode looks its own nodes up by group
	_tile.remove_from_group("tile_nodes")
	_tile.init(tile.pos())
	_tile.square.texture = tile.square.texture
	_tile.hide_aura()
	_tile.show_ledge()
	_tile.scale = Vector2.ONE * TILE_SCALE
	_tile.position = Vector2(0, -TileNode.SIZE * TILE_SCALE * 0.7)
	if promoting_team:
		_tile.show_as_promotion_tile()
		_tile.set_promotion_lit(true)
		Settings.save_knows_promotion()
	_name_label.text = "Promotion tile" if promoting_team else "Tile"
	_notes_label.text = PROMOTION_TILE_NOTES % ("Your" if promoting_team.is_player() else "Enemy") if promoting_team else PLAIN_TILE_NOTES
	_open()

func _open() -> void:
	is_open = true
	_blur.mouse_filter = Control.MOUSE_FILTER_STOP
	show()
	_animate_in()

## A tile has no moves to show, so it goes in the middle
func _set_showing_tile(is_tile: bool) -> void:
	is_showing_tile = is_tile
	if _tile:
		_tile.queue_free()
		_tile = null
	_piece_sprite.visible = not is_tile
	_moves.visible = not is_tile
	_pedestal.position.x = 0.0 if is_tile else _pedestal_x
	_text.position.x = _text_x - _pedestal_x if is_tile else _text_x

func close() -> void:
	if not is_open:
		return
	is_open = false
	# Taps reach the game again while this fades out
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restart_tween()
	_tween.tween_method(_set_blur, _get_blur(), 0.0, 0.18)
	_tween.tween_property(_stage, "modulate:a", 0.0, 0.12)
	_tween.tween_property(_close_hint, "modulate:a", 0.0, 0.12)
	_tween.chain().tween_callback(hide)

func _animate_in() -> void:
	_restart_tween()
	_stage.modulate.a = 1.0
	_close_hint.modulate.a = 0.0
	_pedestal.scale = Vector2(0.7, 0.4)
	_pedestal.modulate.a = 0.0
	_text.position.y = _text_y + 30.0
	_text.modulate.a = 0.0
	_moves.position.x = _moves_x + 80.0
	_moves.modulate.a = 0.0

	_tween.tween_method(_set_blur, _get_blur(), 1.0, 0.25)
	_tween.tween_property(_pedestal, "modulate:a", 1.0, 0.12)
	_tween.tween_property(_pedestal, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_tween.tween_property(_text, "modulate:a", 1.0, 0.2).set_delay(0.1)
	_tween.tween_property(_text, "position:y", _text_y, 0.3).set_delay(0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_moves, "modulate:a", 1.0, 0.2).set_delay(0.1)
	_tween.tween_property(_moves, "position:x", _moves_x, 0.3).set_delay(0.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_close_hint, "modulate:a", 0.6, 0.3).set_delay(0.5)
	if not is_showing_tile:
		_diagram.reveal_markers(0.25)

func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()

func _set_blur(amount: float) -> void:
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", amount)

func _get_blur() -> float:
	return (_blur.material as ShaderMaterial).get_shader_parameter("amount")

func _show_piece(piece_type: Piece.Type, is_white: bool) -> void:
	var texture := PieceIcon.texture_for(piece_type) as AtlasTexture
	_piece_sprite.texture = texture.atlas
	_piece_sprite.region_rect = texture.region
	_piece_sprite.material = PieceSprite2D.material_for(is_white)
	var height := texture.region.size.y
	var piece_scale := minf(PIECE_SCALE, MAX_PIECE_HEIGHT / height)
	_piece_sprite.scale = Vector2.ONE * piece_scale
	_piece_sprite.position.y = -height * piece_scale / 2.0
	_name_label.text = PieceIcon.display_name_for(piece_type)

func _show_notes(pattern: MovePattern) -> void:
	_notes_label.text = PROMOTION_NOTES if pattern.promotes else PUPPET_NOTES if pattern.puppets else ""

func _build_legend(pattern: MovePattern) -> void:
	for child in _legend.get_children():
		child.queue_free()
	var used_flags := {}
	var has_first_move := false
	for flags: int in pattern.squares.values():
		used_flags[flags & ~MovePattern.FIRST_MOVE_ONLY] = true
		if flags & MovePattern.FIRST_MOVE_ONLY:
			has_first_move = true
	for entry: Array in LEGEND_ENTRIES:
		if used_flags.has(entry[0]):
			_legend.add_child(_make_legend_row(entry[0], entry[1]))
	if has_first_move:
		_legend.add_child(_make_legend_row(MovePattern.MOVE | MovePattern.FIRST_MOVE_ONLY, FIRST_MOVE_TEXT))
	if pattern.puppets:
		_legend.add_child(_make_legend_row(MovePattern.SPECIAL, PUPPET_TEXT))
	if pattern.promotes:
		_legend.add_child(_make_promotion_row())

func _make_promotion_row() -> Control:
	var row := _make_legend_row(MovePattern.SPECIAL, PROMOTION_TEXT)
	var swatch := row.get_child(0) as TextureRect
	swatch.texture = MoveDiagram.PROMOTION_TEXTURE
	swatch.modulate = TileNode.LIT_DARK_PROMOTION_COLOR
	return row

func _make_legend_row(flags: int, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var swatch := TextureRect.new()
	swatch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	swatch.custom_minimum_size = SWATCH_SIZE
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	swatch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	MoveDiagram.apply_marker(swatch, flags, SWATCH_SIZE, SWATCH_SIZE.x)
	row.add_child(swatch)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	row.add_child(label)
	return row
