class_name DataConsent extends CanvasLayer

signal closed

## Returns right away if there's nothing to ask
func ask() -> void:
	if not Telemetry.is_available() or Settings.asked_to_share_data:
		return
	show()
	await closed

# Going back leaves the question for after the next fight
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		_close()

func _on_share_button_pressed() -> void:
	Telemetry.set_sharing(true)
	_close()

func _on_decline_button_pressed() -> void:
	Telemetry.set_sharing(false)
	_close()

func _close() -> void:
	hide()
	closed.emit()

func _on_privacy_button_pressed() -> void:
	OS.shell_open(Main.PRIVACY_POLICY_URL)
