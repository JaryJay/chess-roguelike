class_name RunRow extends Button

func show_entry(entry: RunHistory.Entry) -> void:
	%Title.text = RunHistoryScreen.RESULT_NAMES[entry.result]
	%Details.text = "%s, %s" % [entry.setup.faction.display_name, entry.setup.difficulty.display_name]
	%Track.show_run(entry.stats.fights_won, RunHistoryScreen.color_of(entry))
	%Fight.text = "Fight %s" % GameSetup.fight_name(entry.fight_number)
	%Date.text = RunHistoryScreen.date_of(entry)
	for relic in RelicLibrary.from_flags(entry.setup.relics):
		var icon := RelicIcon.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		icon.set_relic(relic)
		%Relics.add_child(icon)
