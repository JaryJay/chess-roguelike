class_name CreditsScreen extends CanvasLayer

const ROW_SCENE := preload("res://frontend/credits/credits_row.tscn")
## Long notices are split into labels of about this many characters, since one label would be too tall to draw
const BLOCK_LENGTH := 2000
const TITLE_SIZE := 80

@onready var _title: Label = %Title
@onready var _scroll: ScrollContainer = %Scroll
@onready var _rows: VBoxContainer = %Rows

var _entries: Array[Credits.Entry]
## The entries opened to get to the current page, and how far each page before it was scrolled
var _path: Array[Credits.Entry] = []
var _scroll_positions: Array[int] = []

func _ready() -> void:
	_entries = Credits.load_entries()
	_show_page()

func _show_page() -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	if _path.is_empty():
		_title.text = "Credits"
		_title.add_theme_font_size_override("font_size", TITLE_SIZE)
		_add_entries(_entries)
		return
	var entry: Credits.Entry = _path.back()
	_set_title(entry.name)
	if entry.children.is_empty():
		_add_notice(entry.notice)
	else:
		_add_entries(entry.children)

## Some libraries have names too long for the usual size
func _set_title(text: String) -> void:
	_title.text = text
	var width := _title.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var font_size := TITLE_SIZE if width < _title.size.x else floori(TITLE_SIZE * _title.size.x / width)
	_title.add_theme_font_size_override("font_size", font_size)

func _add_entries(entries: Array[Credits.Entry]) -> void:
	var section := ""
	for entry in entries:
		if entry.section != section:
			section = entry.section
			_add_heading(section)
		var row: CreditsRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_entry(entry)
		row.pressed.connect(_open.bind(entry))

func _add_heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"TitleLabel"
	label.add_theme_font_size_override("font_size", 48)
	_rows.add_child(label)

func _add_notice(notice: String) -> void:
	for block in split_notice(notice):
		var label := Label.new()
		label.text = block
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 28)
		_rows.add_child(label)

## Only splits between paragraphs
static func split_notice(notice: String) -> PackedStringArray:
	var blocks: PackedStringArray = []
	var block := ""
	for paragraph in notice.split("\n\n"):
		if block.length() > BLOCK_LENGTH:
			blocks.append(block)
			block = ""
		block += paragraph if block.is_empty() else "\n\n" + paragraph
	blocks.append(block)
	return blocks

func _open(entry: Credits.Entry) -> void:
	_scroll_positions.append(_scroll.scroll_vertical)
	_path.append(entry)
	_show_page()
	_scroll.scroll_vertical = 0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()

func _on_back_button_pressed() -> void:
	if _path.is_empty():
		get_tree().change_scene_to_file("res://main.tscn")
		return
	_path.pop_back()
	var position: int = _scroll_positions.pop_back()
	_show_page()
	# The list is only tall enough to scroll once it has been laid out
	await get_tree().process_frame
	_scroll.scroll_vertical = position
