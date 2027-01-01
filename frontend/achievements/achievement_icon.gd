class_name AchievementIcon extends TextureRect

const LOCKED_COLOR := Color(0.6, 0.65, 0.9)

func show_achievement(achievement: Achievement, unlocked: bool) -> void:
	texture = load("res://frontend/%s/textures/%s.tres" % [achievement.icon.get_slice("/", 0), achievement.icon.get_slice("/", 1)])
	material = PieceSprite2D.material_for(unlocked and achievement.icon.begins_with("pieces/"))
	self_modulate = Color.WHITE if unlocked else LOCKED_COLOR
