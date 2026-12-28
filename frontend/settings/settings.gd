class_name Settings

const SETTINGS_PATH := "user://settings.cfg"

static var premoving_enabled: bool = true
## Whether the player has found hold-to-inspect, so its hint can stop showing
static var has_inspected: bool = false

static func load_user_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	premoving_enabled = config.get_value("settings", "premoving_enabled", true)
	has_inspected = config.get_value("hints", "has_inspected", false)

static func save_premoving_enabled(enabled: bool) -> void:
	premoving_enabled = enabled
	_save_value("settings", "premoving_enabled", enabled)

static func save_has_inspected() -> void:
	has_inspected = true
	_save_value("hints", "has_inspected", true)

static func _save_value(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(section, key, value)
	config.save(SETTINGS_PATH)
