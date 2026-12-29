class_name PromotionUI extends ColorRect

signal promotion_chosen(promotion_type: Piece.Type)
signal cancelled

func update_icons() -> void:
	for button: Button in $Center/Panel/Choices.get_children():
		button.material = PieceSprite2D.material_for(Team.PLAYER.is_white())

# Only presses on the dimmed area get this far; the panel stops the rest
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		cancelled.emit()

func _on_queen_button_pressed() -> void:
	promotion_chosen.emit(Piece.Type.QUEEN)
func _on_rook_button_pressed() -> void:
	promotion_chosen.emit(Piece.Type.ROOK)
func _on_bishop_button_pressed() -> void:
	promotion_chosen.emit(Piece.Type.BISHOP)
func _on_knight_button_pressed() -> void:
	promotion_chosen.emit(Piece.Type.KNIGHT)



