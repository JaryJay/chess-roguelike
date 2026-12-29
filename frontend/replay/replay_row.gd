class_name ReplayRow extends Button

func show_entry(entry: ReplayLibrary.Entry) -> void:
	%Title.text = entry.record.headline()
	%Details.text = entry.record.details()
	%Owner.text = "Shared with you" if entry.shared else ""
	%Owner.visible = entry.shared
	var time_zone: int = Time.get_time_zone_from_system().bias * 60
	%Date.text = Time.get_date_string_from_unix_time(entry.saved_at + time_zone)
