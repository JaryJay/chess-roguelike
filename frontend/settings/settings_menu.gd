class_name SettingsMenu extends CanvasLayer

@onready var _premoving_checkbox: CheckButton = %PremovingCheckBox

func open() -> void:
	_premoving_checkbox.set_pressed_no_signal(Settings.premoving_enabled)
	show()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("open_settings"):
		hide()
		get_viewport().set_input_as_handled()

func _on_premoving_checkbox_toggled(enabled: bool) -> void:
	Settings.save_premoving_enabled(enabled)

func _on_back_button_pressed() -> void:
	hide()
