class_name RelicButton extends Button

const USED_ALPHA := 0.45

@onready var _icon: RelicIcon = $Icon

var relic: Relic

func set_relic(_relic: Relic) -> void:
	relic = _relic
	_icon.set_relic(relic)

func set_used(used: bool) -> void:
	modulate.a = USED_ALPHA if used else 1.0

func pulse() -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 1.35, 0.15).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
