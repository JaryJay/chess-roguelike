class_name RunSummary extends CanvasLayer

signal closed

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _stats: GridContainer = %Stats
@onready var _army_area: Control = %ArmyArea
@onready var _army: ArmyBar = %Army

func open(stats: RunStats, setup: GameSetup, title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	var seconds := stats.seconds()
	var rows := {
		"Fights won": str(stats.fights_won),
		"Bosses defeated": "%d / %d" % [stats.bosses_defeated, Game.NUM_BOSSES],
		"Moves made": str(stats.moves),
		"Promotions": str(stats.promotions),
		"Pieces captured": str(stats.captured),
		"Pieces lost": str(stats.lost),
		"Difficulty": setup.difficulty.display_name,
		"Time": "%d:%02d" % [seconds / 60, seconds % 60],
	}
	if setup.classic_mode:
		rows.erase("Bosses defeated")
	for label: String in rows:
		_add_cell(label, HORIZONTAL_ALIGNMENT_LEFT, Color(0.6, 0.62, 0.74))
		_add_cell(rows[label], HORIZONTAL_ALIGNMENT_RIGHT, Color(0.92, 0.91, 0.9))
	show()
	# Classic mode has no drafted army to show
	_army_area.visible = not setup.piece_types.is_empty()
	var army: Array[Piece.Type] = [Piece.Type.KING]
	army.append_array(setup.piece_types)
	_army.set_piece_types(army)
	_fit_army.call_deferred()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.5)

func _add_cell(text: String, alignment: HorizontalAlignment, color: Color) -> void:
	var cell := Label.new()
	cell.text = text
	cell.custom_minimum_size.x = 260
	cell.horizontal_alignment = alignment
	cell.add_theme_color_override("font_color", color)
	cell.add_theme_font_size_override("font_size", 30)
	_stats.add_child(cell)

func _fit_army() -> void:
	_army.position = _army_area.size / 2.0
	_army.max_width = _army_area.size.x

func _on_continue_button_pressed() -> void:
	closed.emit()
