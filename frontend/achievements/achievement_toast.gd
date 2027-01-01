extends CanvasLayer

## Shows each achievement as it's unlocked, on top of whatever screen the player is on

const SHOW_TIME := 3.0
const SLIDE_TIME := 0.35
const MARGIN := 24.0

@onready var _panel: PanelContainer = $Panel

var _waiting: Array[Achievement] = []

func _ready() -> void:
	hide()
	Achievements.unlocked.connect(_on_unlocked)

func _on_unlocked(achievement: Achievement) -> void:
	_waiting.append(achievement)
	if not visible:
		_show_next()

func _show_next() -> void:
	if _waiting.is_empty():
		hide()
		return
	var achievement: Achievement = _waiting.pop_front()
	%Icon.show_achievement(achievement, true)
	%Title.text = achievement.display_name
	show()
	_panel.reset_size()
	var hidden_y := -_panel.size.y - MARGIN
	_panel.position.y = hidden_y
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_panel, "position:y", MARGIN, SLIDE_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_interval(SHOW_TIME)
	tween.tween_property(_panel, "position:y", hidden_y, SLIDE_TIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(_show_next)
