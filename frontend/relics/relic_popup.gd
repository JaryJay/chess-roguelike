class_name RelicPopup extends CanvasLayer

## Explains a relic, and lets the player use the Pocket Watch during a fight

signal take_back_pressed

@onready var _icon: RelicIcon = %Icon
@onready var _name: Label = %Name
@onready var _description: Label = %Description
@onready var _take_back_button: Button = %TakeBackButton

func open(relic: Relic, in_fight: bool = true) -> void:
	_icon.set_relic(relic)
	_name.text = relic.display_name
	_description.text = relic.description
	_take_back_button.visible = in_fight and relic.flag == RuleSet.Relics.POCKET_WATCH
	show()

func close() -> void:
	hide()

func set_pocket_watch(can_take_back: bool, used: bool) -> void:
	_take_back_button.disabled = not can_take_back
	_take_back_button.text = "Already used this fight" if used else "Take back move"

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("open_settings"):
		get_viewport().set_input_as_handled()
		close()

func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		close()

func _on_take_back_button_pressed() -> void:
	close()
	take_back_pressed.emit()

func _on_close_button_pressed() -> void:
	close()
