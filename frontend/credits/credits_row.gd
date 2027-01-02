class_name CreditsRow extends Button

@onready var _name: Label = %Name
@onready var _license: Label = %License

func show_entry(entry: Credits.Entry) -> void:
	_name.text = entry.name
	_license.text = entry.license if entry.children.is_empty() else "%d parts" % entry.children.size()
