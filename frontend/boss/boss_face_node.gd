class_name BossFaceNode extends CanvasLayer

@onready var face_container: Control = $FaceContainer
@onready var avatar_anchor: Node2D = $FaceContainer/Mask/AvatarAnchor
@onready var name_label: Label = $FaceContainer/Nameplate/NameLabel
@onready var bubble: Control = $Bubble
@onready var bubble_panel: PanelContainer = $Bubble/Panel
@onready var bubble_label: Label = $Bubble/Panel/Text

var _avatar: BossAvatar = null
var _queue: Array[String] = []
var _speaking: bool = false
var _typewriter_tween: Tween = null

func setup(boss_data: Bosses.BossData) -> void:
	name_label.text = boss_data.name
	clear()
	if _avatar:
		_avatar.queue_free()
	_avatar = load(boss_data.avatar).instantiate()
	avatar_anchor.add_child(_avatar)
	show()
	face_container.position.x = -320.0
	create_tween().tween_property(face_container, "position:x", 20.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func react(animation: StringName) -> void:
	_avatar.react(animation)

func clear() -> void:
	_queue.clear()
	_speaking = false
	if _typewriter_tween:
		_typewriter_tween.kill()
	bubble.hide()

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
	bubble_label.text = text
	bubble_label.visible_characters = 0
	# The wrapped label only knows its height a frame later, and containers never shrink on their own
	bubble_panel.reset_size.call_deferred()
	bubble.modulate.a = 0.0
	bubble.scale = Vector2(0.8, 0.8)
	bubble.show()

	var tw := create_tween().set_parallel(true)
	tw.tween_property(bubble, "modulate:a", 1.0, 0.2)
	tw.tween_property(bubble, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _typewriter_tween:
		_typewriter_tween.kill()
	_typewriter_tween = create_tween()
	_typewriter_tween.tween_interval(0.2)
	_typewriter_tween.tween_property(bubble_label, "visible_characters", text.length(), text.length() * 0.03)
	_typewriter_tween.tween_interval(2.5 + text.length() * 0.025)
	_typewriter_tween.tween_callback(_hide_bubble)

func _hide_bubble() -> void:
	_typewriter_tween = create_tween()
	_typewriter_tween.tween_property(bubble, "modulate:a", 0.0, 0.3)
	_typewriter_tween.tween_callback(bubble.hide)
	_typewriter_tween.tween_callback(_next_in_queue)
