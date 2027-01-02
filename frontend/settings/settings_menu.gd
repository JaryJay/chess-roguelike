class_name SettingsMenu extends CanvasLayer

signal privacy_policy_pressed

@onready var _premoving_checkbox: CheckButton = %PremovingCheckBox
@onready var _sound_checkbox: CheckButton = %SoundCheckBox
@onready var _share_data_checkbox: CheckButton = %ShareDataCheckBox

func open() -> void:
	_premoving_checkbox.set_pressed_no_signal(Settings.premoving_enabled)
	_sound_checkbox.set_pressed_no_signal(Settings.sound_enabled)
	_share_data_checkbox.visible = Telemetry.is_available()
	_share_data_checkbox.set_pressed_no_signal(Settings.share_data)
	show()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("open_settings"):
		hide()
		get_viewport().set_input_as_handled()

func _on_premoving_checkbox_toggled(enabled: bool) -> void:
	Settings.save_premoving_enabled(enabled)

func _on_sound_checkbox_toggled(enabled: bool) -> void:
	Settings.save_sound_enabled(enabled)

func _on_share_data_checkbox_toggled(enabled: bool) -> void:
	Telemetry.set_sharing(enabled)

func _on_privacy_button_pressed() -> void:
	privacy_policy_pressed.emit()

func _on_back_button_pressed() -> void:
	hide()
