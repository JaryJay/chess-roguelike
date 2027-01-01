class_name ColumnChart extends Control

## Draws one column per value, with an optional label under it

signal column_pressed(index: int)

const TEXT_COLOR := Color("#cdbfbd")
const GRID_COLOR := Color(1, 1, 1, 0.14)
const FONT_SIZE := 22
const LABEL_HEIGHT := 34.0
const MAX_COLUMN_WIDTH := 36.0
## Keeps a value of 0 visible
const MIN_COLUMN_HEIGHT := 5.0

class Column:
	var value: int
	var color: Color
	var label: String
	func _init(_value: int, _color: Color, _label: String = "") -> void:
		value = _value
		color = _color
		label = _label

## Names of the values that get a line across the chart
var grid: Dictionary[int, String] = {}
## Writes each value above its column, except for 0
var show_values := false
var _columns: Array[Column] = []
var _max_value := 1

func show_columns(columns: Array[Column], max_value: int) -> void:
	_columns = columns
	_max_value = maxi(max_value, 1)
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var plot := _plot()
	for value: int in grid:
		var y := plot.end.y - plot.size.y * value / _max_value
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), GRID_COLOR, 2.0)
		draw_string(font, Vector2(0, y + FONT_SIZE * 0.35), grid[value], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, TEXT_COLOR)
	draw_line(Vector2(plot.position.x, plot.end.y), plot.end, GRID_COLOR, 2.0)
	for i in _columns.size():
		var column := _columns[i]
		var slot := _slot(i)
		var width := minf(slot.size.x * 0.7, MAX_COLUMN_WIDTH)
		var height := maxf(plot.size.y * column.value / _max_value, MIN_COLUMN_HEIGHT if not show_values else 0.0)
		var box := StyleBoxFlat.new()
		box.bg_color = column.color
		box.corner_radius_top_left = 6
		box.corner_radius_top_right = 6
		if height > 0.0:
			draw_style_box(box, Rect2(slot.get_center().x - width / 2.0, plot.end.y - height, width, height))
		if show_values and column.value > 0:
			_draw_centered(font, str(column.value), slot, plot.end.y - height - 8.0)
		_draw_centered(font, column.label, slot, plot.end.y + LABEL_HEIGHT - 8.0)

func _draw_centered(font: Font, text: String, slot: Rect2, y: float) -> void:
	draw_string(font, Vector2(slot.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, slot.size.x, FONT_SIZE, TEXT_COLOR)

func _plot() -> Rect2:
	var left := 0.0
	for text: String in grid.values():
		left = maxf(left, get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 16.0)
	var has_labels := _columns.any(func(c: Column): return not c.label.is_empty())
	var bottom := LABEL_HEIGHT if has_labels else 2.0
	# Leaves room for the value or line label at the very top
	var top := float(FONT_SIZE) + 10.0 if show_values else FONT_SIZE / 2.0
	return Rect2(left, top, size.x - left, size.y - top - bottom)

func _slot(index: int) -> Rect2:
	var plot := _plot()
	var width := plot.size.x / _columns.size()
	return Rect2(plot.position.x + index * width, 0, width, size.y)

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in _columns.size():
		if _slot(i).has_point(event.position):
			accept_event()
			column_pressed.emit(i)
			return
