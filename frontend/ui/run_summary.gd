class_name RunSummary extends CanvasLayer

signal closed

@onready var _root: Control = $Root
@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _stats: GridContainer = %Stats
@onready var _army_area: Control = %ArmyArea
@onready var _army: ArmyBar = %Army
@onready var _continue_button: Button = $Root/Center/Column/ContinueButton

func open(stats: RunStats, setup: GameSetup, title: String, subtitle: String, button_text: String = "Continue") -> void:
	_title.text = title
	_subtitle.text = subtitle
	_continue_button.text = button_text
	var seconds := stats.seconds()
	var rows := {
		"Games won" if setup.classic_mode else "Fights won": str(stats.fights_won),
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
		_add_cell(label, HORIZONTAL_ALIGNMENT_LEFT, Color("#cdbfbd"))
		_add_cell(rows[label], HORIZONTAL_ALIGNMENT_RIGHT, Color("#f9f2ed"))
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
	cell.add_theme_font_size_override("font_size", 28)
	_stats.add_child(cell)

func _fit_army() -> void:
	_army.position = _army_area.size / 2.0
	_army.max_width = _army_area.size.x

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		closed.emit()

func _on_continue_button_pressed() -> void:
	closed.emit()
