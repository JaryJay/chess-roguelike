class_name PromotionUI extends ColorRect

signal promotion_chosen(promotion_type: Piece.Type)
signal cancelled

func update_icons() -> void:
	var is_white := Team.PLAYER.is_white()
	$Center/Panel/Choices/QueenButton.icon = PieceIcon.texture_for(Piece.Type.QUEEN, is_white)
	$Center/Panel/Choices/RookButton.icon = PieceIcon.texture_for(Piece.Type.ROOK, is_white)
	$Center/Panel/Choices/BishopButton.icon = PieceIcon.texture_for(Piece.Type.BISHOP, is_white)
	$Center/Panel/Choices/KnightButton.icon = PieceIcon.texture_for(Piece.Type.KNIGHT, is_white)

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



