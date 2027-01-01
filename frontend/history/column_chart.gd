class_name ColumnChart extends Control

## Draws one column per value, with the value above it and an optional label under it

const TEXT_COLOR := Color("#cdbfbd")
const BASELINE_COLOR := Color(1, 1, 1, 0.14)
const FONT_SIZE := 22
const LABEL_HEIGHT := 34.0
const MAX_COLUMN_WIDTH := 36.0

class Column:
	var value: int
	var text: String
	var label: String
	func _init(_value: int, _text: String, _label: String = "") -> void:
		value = _value
		text = _text
		label = _label

var _columns: Array[Column] = []
var _color: Color
var _max_value := 1

func show_columns(columns: Array[Column], color: Color, max_value: int) -> void:
	_columns = columns
	_color = color
	_max_value = maxi(max_value, 1)
	queue_redraw()

func _draw() -> void:
	# Leaves room for the value above the tallest column
	var top := FONT_SIZE + 10.0
	var has_labels := _columns.any(func(c: Column): return not c.label.is_empty())
	var bottom := size.y - (LABEL_HEIGHT if has_labels else 2.0)
	draw_line(Vector2(0, bottom), Vector2(size.x, bottom), BASELINE_COLOR, 2.0)
	var box := StyleBoxFlat.new()
	box.bg_color = _color
	box.corner_radius_top_left = 6
	box.corner_radius_top_right = 6
	var slot := size.x / _columns.size()
	var width := minf(slot * 0.7, MAX_COLUMN_WIDTH)
	for i in _columns.size():
		var column := _columns[i]
		if column.value > 0:
			var height := (bottom - top) * column.value / _max_value
			draw_style_box(box, Rect2((i + 0.5) * slot - width / 2.0, bottom - height, width, height))
			_draw_centered(column.text, i * slot, slot, bottom - height - 8.0)
		_draw_centered(column.label, i * slot, slot, bottom + LABEL_HEIGHT - 8.0)

func _draw_centered(text: String, x: float, width: float, y: float) -> void:
	draw_string(get_theme_default_font(), Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, FONT_SIZE, TEXT_COLOR)
