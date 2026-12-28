class_name GearButton extends TextureButton

const SPIN_TIME := 0.6

var _spin_tween: Tween

func _pressed() -> void:
	if _spin_tween:
		_spin_tween.kill()
	_spin_tween = create_tween()
	_spin_tween.tween_property(self, "rotation", 0.0, SPIN_TIME).from(-TAU) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
