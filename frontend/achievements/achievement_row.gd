class_name AchievementRow extends PanelContainer

func show_achievement(achievement: Achievement) -> void:
	var unlocked := Achievements.is_unlocked(achievement)
	%Icon.show_achievement(achievement, unlocked)
	%Title.text = achievement.display_name
	%Description.text = achievement.description
	%Progress.visible = achievement.goal > 1 and not unlocked
	%Progress.text = "%d / %d" % [Achievements.get_progress(achievement), achievement.goal]
	%Texts.modulate.a = 1.0 if unlocked else 0.6
