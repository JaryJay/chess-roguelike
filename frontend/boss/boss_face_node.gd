class_name BossFaceNode extends CanvasLayer

@onready var face_rect: ColorRect = $FaceContainer/FaceRect
@onready var name_label: Label = $FaceContainer/NameLabel
@onready var bubble_panel: Panel = $BubblePanel
@onready var bubble_label: RichTextLabel = $BubblePanel/BubbleLabel

var _queue: Array[String] = []
var _speaking: bool = false
var _typewriter_tween: Tween = null

func setup(boss_data: Bosses.BossData) -> void:
	name_label.text = boss_data.name
	_set_face_color(boss_data.id)
	show()

func say(text: String) -> void:
	_queue.append(text)
	if not _speaking:
		_next_in_queue()

func _next_in_queue() -> void:
	if _queue.is_empty():
		_speaking = false
		return
	_speaking = true
	var text: String = _queue.pop_front()
	_show_bubble(text)

func _show_bubble(text: String) -> void:
	bubble_label.text = ""
	bubble_panel.modulate.a = 0.0
	bubble_panel.scale = Vector2(0.8, 0.8)
	bubble_panel.show()

	var tw := create_tween().set_parallel(true)
	tw.tween_property(bubble_panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(bubble_panel, "scale", Vector2(1.0, 1.0), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Typewriter effect
	if _typewriter_tween:
		_typewriter_tween.kill()
	_typewriter_tween = create_tween()
	_typewriter_tween.tween_interval(0.2)
	for i in text.length():
		_typewriter_tween.tween_callback(func(): bubble_label.text += text[bubble_label.text.length()])
		_typewriter_tween.tween_interval(0.03)

	# Linger then fade out
	var linger := 2.5 + text.length() * 0.025
	_typewriter_tween.tween_interval(linger)
	_typewriter_tween.tween_callback(_hide_bubble)

func _hide_bubble() -> void:
	var tw := create_tween()
	tw.tween_property(bubble_panel, "modulate:a", 0.0, 0.3)
	tw.tween_callback(bubble_panel.hide)
	tw.tween_callback(_next_in_queue)

func _set_face_color(boss_id: String) -> void:
	match boss_id:
		"boss_01": face_rect.color = Color(0.4, 0.2, 0.2)
		"boss_02": face_rect.color = Color(0.2, 0.3, 0.5)
		"boss_03": face_rect.color = Color(0.3, 0.1, 0.4)
		_: face_rect.color = Color(0.3, 0.3, 0.3)
