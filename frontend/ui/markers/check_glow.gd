class_name CheckGlow extends Node2D

const LIT_ALPHA := 0.5
const PULSE_ALPHA := 0.75

var is_lit: bool = false
var _tween: Tween = null

func light(new_position: Vector2, delay: float = 0.0) -> void:
	is_lit = true
	position = new_position
	scale = Vector2.ONE
	modulate.a = 0.0
	_restart_tween()
	_tween.tween_interval(delay)
	_tween.tween_property(self, "modulate:a", LIT_ALPHA, 0.15)

func clear() -> void:
	is_lit = false
	_restart_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.15)

## Also works on a king that isn't in check, where the glow fades out again
func pulse(new_position: Vector2) -> void:
	position = new_position
	_restart_tween()
	_tween.tween_property(self, "modulate:a", PULSE_ALPHA, 0.05)
	for i in 2:
		_tween.tween_property(self, "scale", Vector2.ONE * 1.25, 0.12)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.18)
	_tween.tween_property(self, "modulate:a", LIT_ALPHA if is_lit else 0.0, 0.2)

func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
