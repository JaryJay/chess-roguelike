class_name PieceInfoPanel extends PanelContainer

const LEGEND_ENTRIES: Array = [
	[MovePattern.MOVE | MovePattern.CAPTURE, "Moves or captures"],
	[MovePattern.MOVE, "Moves only (can't capture)"],
	[MovePattern.CAPTURE, "Captures only"],
]
const FIRST_MOVE_TEXT := "Faded: first move only"

@onready var _title_label: Label = %TitleLabel
@onready var _diagram: MoveDiagram = %MoveDiagram
@onready var _notes_label: Label = %NotesLabel
@onready var _legend: VBoxContainer = %Legend

var shown_type: Piece.Type = Piece.Type.UNSET

func _ready() -> void:
	_show(Piece.Type.UNSET)

func clear() -> void:
	_show(Piece.Type.UNSET)

func show_piece(piece_type: Piece.Type) -> void:
	_show(piece_type)

func _show(piece_type: Piece.Type) -> void:
	shown_type = piece_type
	var has_piece := piece_type != Piece.Type.UNSET
	_diagram.visible = has_piece
	_legend.visible = has_piece
	_notes_label.visible = has_piece
	if not has_piece:
		_title_label.text = "Pieces"
		return

	_title_label.text = PieceIcon.display_name_for(piece_type)
	_diagram.set_piece(piece_type)
	var pattern := _diagram.pattern

	var notes: PackedStringArray = []
	if not pattern.unbounded_dirs.is_empty():
		notes.append("Arrows: keeps going to the edge of the board.")
	if pattern.promotes:
		notes.append("Promotes on the far edge.")
	_notes_label.text = "\n".join(notes)
	_notes_label.visible = not notes.is_empty()

	_build_legend(pattern)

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

func _make_legend_row(flags: int, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var swatch := TextureRect.new()
	swatch.texture = MoveDiagram.marker_texture(flags)
	swatch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	swatch.custom_minimum_size = Vector2(22, 22)
	swatch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	swatch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	swatch.modulate = MoveDiagram.marker_color(flags)
	row.add_child(swatch)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	row.add_child(label)
	return row
