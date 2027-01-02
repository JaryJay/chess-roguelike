class_name WinBars extends GridContainer

## A row per name, with a bar for how many of its runs were won

const BAR_HEIGHT := 20.0

func _init() -> void:
	columns = 3
	add_theme_constant_override("h_separation", 20)
	add_theme_constant_override("v_separation", 8)

func add_row(text: String, wins: int, runs: int) -> void:
	_add_label(text, Color("#cdbfbd"), HORIZONTAL_ALIGNMENT_LEFT)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxi(runs, 1)
	bar.step = 1
	bar.value = wins
	bar.custom_minimum_size.y = BAR_HEIGHT
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.1)))
	bar.add_theme_stylebox_override("fill", _box(RunHistoryScreen.WIN_COLOR))
	add_child(bar)
	_add_label("%d / %d" % [wins, runs] if runs > 0 else "-", Color("#f9f2ed"), HORIZONTAL_ALIGNMENT_RIGHT)

func _add_label(text: String, color: Color, alignment: HorizontalAlignment) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 26)
	add_child(label)

func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	return box
