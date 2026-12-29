@tool class_name PieceSprite2D extends Sprite2D

enum PieceColor {
	BLACK,
	WHITE,
}

## The sprites are drawn in black, so only white pieces need a material
const WHITE_MATERIAL := preload("res://frontend/pieces/white_piece.tres")

@export var color: PieceColor = PieceColor.WHITE :
	set(value):
		color = value
		material = material_for(color == PieceColor.WHITE)

static func material_for(is_white: bool) -> Material:
	return WHITE_MATERIAL if is_white else null

func _ready() -> void:
	material = material_for(color == PieceColor.WHITE)
