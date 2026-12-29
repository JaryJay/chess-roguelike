extends Node

## Makes Android's back button do what Escape does, or leave the game if nothing on screen uses it

func _notification(what: int) -> void:
	# Screens can't be changed while the tree is still passing the notification around
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back.call_deferred()

func _go_back() -> void:
	var event := InputEventAction.new()
	event.action = "open_settings"
	event.pressed = true
	get_viewport().push_input(event)
	if not get_viewport().is_input_handled():
		get_tree().quit()
