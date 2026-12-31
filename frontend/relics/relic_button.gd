class_name RelicButton extends TextureButton

const USED_ALPHA := 0.45
const PRESSED_SCALE := Vector2.ONE * 0.88

var relic: Relic
var _tween: Tween

func _ready() -> void:
	button_down.connect(_scale_to.bind(PRESSED_SCALE, 0.08))
	button_up.connect(_scale_to.bind(Vector2.ONE, 0.15))

func set_relic(_relic: Relic) -> void:
	relic = _relic
	texture_normal = RelicIcon.texture_for(relic)

func set_used(used: bool) -> void:
	modulate.a = USED_ALPHA if used else 1.0

func pulse() -> void:
	_scale_to(Vector2.ONE * 1.35, 0.15)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _scale_to(target: Vector2, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", target, time).set_trans(Tween.TRANS_QUAD)
