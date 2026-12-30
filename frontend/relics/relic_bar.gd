class_name RelicBar extends VBoxContainer

signal relic_pressed(relic: Relic)

const BUTTON_SCENE := preload("res://frontend/relics/relic_button.tscn")

var _buttons: Dictionary[RuleSet.Relics, RelicButton] = {}

func _ready() -> void:
	# Remove the editor placeholders
	for child in get_children():
		child.queue_free()

func set_relics(flags: int) -> void:
	for button: RelicButton in _buttons.values():
		button.queue_free()
	_buttons.clear()
	for relic in RelicLibrary.from_flags(flags):
		var button: RelicButton = BUTTON_SCENE.instantiate()
		add_child(button)
		button.set_relic(relic)
		button.pressed.connect(relic_pressed.emit.bind(relic))
		_buttons[relic.flag] = button

## From the bottom of the screen
func space_taken() -> float:
	if _buttons.is_empty():
		return 0.0
	var button_height: float = _buttons.values()[0].custom_minimum_size.y
	return -offset_bottom + _buttons.size() * (button_height + get_theme_constant("separation"))

func set_used(flag: RuleSet.Relics, used: bool) -> void:
	if _buttons.has(flag):
		_buttons[flag].set_used(used)

func pulse(flag: RuleSet.Relics) -> void:
	if _buttons.has(flag):
		_buttons[flag].pulse()
