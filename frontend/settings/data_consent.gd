extends CanvasLayer

signal privacy_policy_pressed

func _on_share_button_pressed() -> void:
	_answer(true)

func _on_decline_button_pressed() -> void:
	_answer(false)

func _answer(share: bool) -> void:
	Telemetry.set_sharing(share)
	hide()

func _on_privacy_button_pressed() -> void:
	privacy_policy_pressed.emit()
