class_name RunHistoryScreen extends CanvasLayer

const WIN_COLOR := Color("#eebc84")
const LOSS_COLOR := Color("#8b92ea")
const PIECE_COLOR := Color("#cdbfbd")
const RESULT_NAMES: Dictionary[RunHistory.Result, String] = {
	RunHistory.Result.VICTORY: "Victory",
	RunHistory.Result.DEFEAT: "Defeat",
	RunHistory.Result.CONCEDED: "Gave up",
}
const MAX_ROWS := 50

const ROW_SCENE := preload("res://frontend/history/run_row.tscn")
const SUMMARY_SCENE := preload("res://frontend/ui/run_summary.tscn")

@onready var _tabs: Control = %Tabs
@onready var _runs_tab: Button = %RunsTab
@onready var _empty: Control = %Empty
@onready var _stats: Control = %Stats
@onready var _tiles: Control = %Tiles
@onready var _pieces: ColumnChart = %Pieces
@onready var _piece_icons: Control = %PieceIcons
@onready var _endings: ColumnChart = %Endings
@onready var _factions: WinBars = %Factions
@onready var _difficulties: WinBars = %Difficulties
@onready var _scroll: Control = %Scroll
@onready var _rows: VBoxContainer = %Rows

var _runs: Array[RunHistory.Entry]

func _ready() -> void:
	_runs = RunHistory.list()
	_empty.visible = _runs.is_empty()
	_stats.visible = not _runs.is_empty()
	# Still takes up space when hidden, which keeps the title centred
	_tabs.modulate.a = 0.0 if _runs.is_empty() else 1.0
	for tab: Button in _tabs.get_children():
		tab.disabled = _runs.is_empty()
	if _runs.is_empty():
		return
	_runs_tab.toggled.connect(_show_runs)
	_add_tiles()
	_show_pieces()
	_show_endings()
	for faction in Config.factions:
		_add_wins(_factions, faction.display_name, func(r: RunHistory.Entry): return r.setup.faction == faction)
	for difficulty in Config.difficulties:
		_add_wins(_difficulties, difficulty.display_name, func(r: RunHistory.Entry): return r.setup.difficulty == difficulty)

static func is_win(run: RunHistory.Entry) -> bool:
	return run.result == RunHistory.Result.VICTORY

static func color_of(run: RunHistory.Entry) -> Color:
	return WIN_COLOR if is_win(run) else LOSS_COLOR

static func date_of(run: RunHistory.Entry) -> String:
	var time_zone: int = Time.get_time_zone_from_system().bias * 60
	return Time.get_date_string_from_unix_time(run.ended_at + time_zone)

static func format_time(seconds: int) -> String:
	if seconds < 60:
		return "%ds" % seconds
	if seconds < 3600:
		return "%dm" % (seconds / 60)
	return "%dh %dm" % [seconds / 3600, seconds / 60 % 60]

func _add_tiles() -> void:
	var wins := _runs.filter(is_win).size()
	var furthest := 0
	var captured := 0
	var seconds := 0
	for run in _runs:
		furthest = maxi(furthest, run.fight_number)
		captured += run.stats.captured
		seconds += run.stats.seconds()
	_add_tile("Runs", str(_runs.size()))
	_add_tile("Wins", str(wins))
	_add_tile("Win rate", "%d%%" % roundi(100.0 * wins / _runs.size()))
	_add_tile("Furthest fight", GameSetup.fight_name(furthest))
	_add_tile("Captures", str(captured))
	_add_tile("Time played", format_time(seconds))

func _add_tile(label: String, value: String) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	tile.add_child(column)
	var value_label := Label.new()
	value_label.text = value
	value_label.theme_type_variation = &"TitleLabel"
	value_label.add_theme_font_size_override("font_size", 52)
	var name_label := Label.new()
	name_label.text = label
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", Color("#cdbfbd"))
	for l: Label in [value_label, name_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(l)
	_tiles.add_child(tile)

func _show_pieces() -> void:
	var counts: Dictionary[Piece.Type, int] = {}
	for type: Piece.Type in Piece.TYPE_TO_STRING:
		# Every army has a king
		if type != Piece.Type.KING:
			counts[type] = _runs.filter(func(r: RunHistory.Entry): return r.setup.piece_types.has(type)).size()
	var types := counts.keys()
	types.sort_custom(func(a: Piece.Type, b: Piece.Type):
		return counts[a] > counts[b] if counts[a] != counts[b] else PieceRules.is_shown_before(a, b))
	var columns: Array[ColumnChart.Column] = []
	for type: Piece.Type in types:
		columns.append(ColumnChart.Column.new(counts[type], "%d%%" % roundi(100.0 * counts[type] / _runs.size())))
		_piece_icons.add_child(_create_piece_icon(type))
	_pieces.show_columns(columns, PIECE_COLOR, _runs.size())

func _create_piece_icon(type: Piece.Type) -> TextureRect:
	var icon := TextureRect.new()
	# Without the margin that places it on a board tile
	icon.texture = PieceIcon.texture_for(type).duplicate()
	icon.texture.margin = Rect2()
	icon.material = PieceSprite2D.WHITE_MATERIAL
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return icon

func _show_endings() -> void:
	var counts: Array[int] = []
	counts.resize(RunHistory.last_fight())
	for run in _runs:
		if not is_win(run):
			counts[clampi(run.fight_number, 1, counts.size()) - 1] += 1
	var columns: Array[ColumnChart.Column] = []
	for i in counts.size():
		var is_boss := (i + 1) % GameSetup.BOSS_INTERVAL == 0
		columns.append(ColumnChart.Column.new(counts[i], str(counts[i]), "Boss" if is_boss else GameSetup.fight_name(i + 1)))
	_endings.show_columns(columns, LOSS_COLOR, counts.max())

func _add_wins(bars: WinBars, text: String, matches: Callable) -> void:
	var runs := _runs.filter(matches)
	bars.add_row(text, runs.filter(is_win).size(), runs.size())

func _show_runs(enabled: bool) -> void:
	_stats.visible = not enabled
	_scroll.visible = enabled
	if enabled and _rows.get_child_count() == 0:
		_add_rows()

func _add_rows() -> void:
	var latest := _runs.slice(-MAX_ROWS)
	latest.reverse()
	for run in latest:
		var row: RunRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_entry(run)
		row.pressed.connect(_open.bind(run))
	if _runs.size() > MAX_ROWS:
		var note := Label.new()
		note.text = "Last %d runs" % MAX_ROWS
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 28)
		_rows.add_child(note)

func _open(run: RunHistory.Entry) -> void:
	var summary: RunSummary = SUMMARY_SCENE.instantiate()
	add_child(summary)
	summary.closed.connect(summary.queue_free)
	summary.open(run.stats, run.setup, RESULT_NAMES[run.result],
		"%s, fight %s" % [run.setup.faction.display_name, GameSetup.fight_name(run.fight_number)], "Back")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()

func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
	queue_free()
