class_name FightTrack extends Control

## A mark for every fight in a run, bigger for bosses, filled in up to the last one won

const EMPTY_COLOR := Color(1, 1, 1, 0.16)
const GAP := 6.0
const HEIGHT := 14.0
const BOSS_HEIGHT := 30.0

var _won := 0
var _color: Color

func show_run(won: int, color: Color) -> void:
	_won = won
	_color = color
	queue_redraw()

func _draw() -> void:
	var count := RunHistory.last_fight()
	var width := (size.x - GAP * (count - 1)) / count
	for i in count:
		var is_boss := (i + 1) % GameSetup.BOSS_INTERVAL == 0
		var height := BOSS_HEIGHT if is_boss else HEIGHT
		var box := StyleBoxFlat.new()
		box.bg_color = _color if i < _won else EMPTY_COLOR
		box.set_corner_radius_all(4)
		draw_style_box(box, Rect2(i * (width + GAP), (size.y - height) / 2.0, width, height))
