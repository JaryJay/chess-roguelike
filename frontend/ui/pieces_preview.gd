class_name PiecesPreview extends FlowContainer

signal piece_pressed(piece_type: Piece.Type)

@onready var piece_texture_rect_template: TextureRect = $PieceTextureRectTemplate

func set_piece_types(piece_types: Array[Piece.Type], team: Team = Team.PLAYER) -> void:
	var sorted_piece_types: Array[Piece.Type] = piece_types.duplicate()
	sorted_piece_types.sort_custom(PieceRules.is_shown_before)

	for child: Control in get_children():
		if child != piece_texture_rect_template:
			child.queue_free()
	for piece_type in sorted_piece_types:
		var piece_texture_rect: TextureRect = piece_texture_rect_template.duplicate()
		piece_texture_rect.texture = PieceIcon.texture_for(piece_type)
		piece_texture_rect.material = PieceSprite2D.material_for(team == Team.PLAYER)
		piece_texture_rect.gui_input.connect(func(event: InputEvent):
			var button := event as InputEventMouseButton
			if button and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
				piece_pressed.emit(piece_type))
		piece_texture_rect.show()
		add_child(piece_texture_rect)
