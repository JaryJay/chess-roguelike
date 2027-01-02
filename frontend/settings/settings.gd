class_name Settings

const SETTINGS_PATH := "user://settings.cfg"

static var premoving_enabled: bool = true
static var sound_enabled: bool = true
## Whether the player has held a piece to inspect it, so that hint can stop showing
static var has_inspected_piece: bool = false
## The same for holding a tile
static var has_inspected_tile: bool = false
## Names of the pieces that aren't in normal chess and that the player has looked up
static var inspected_pieces: Array = []
## Whether the player has looked at a piece that promotes, or promoted one
static var knows_promotion: bool = false
static var share_data: bool = false
## True until the settings are loaded, so that tests don't record anything
static var asked_to_share_data: bool = true

static func load_user_settings() -> void:
	asked_to_share_data = false
	share_data = false
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	premoving_enabled = config.get_value("settings", "premoving_enabled", true)
	sound_enabled = config.get_value("settings", "sound_enabled", true)
	has_inspected_piece = config.get_value("hints", "has_inspected_piece", false)
	has_inspected_tile = config.get_value("hints", "has_inspected_tile", false)
	inspected_pieces = config.get_value("hints", "inspected_pieces", [])
	knows_promotion = config.get_value("hints", "knows_promotion", false)
	share_data = config.get_value("settings", "share_data", false)
	asked_to_share_data = config.has_section_key("settings", "share_data")

static func save_premoving_enabled(enabled: bool) -> void:
	premoving_enabled = enabled
	_save_value("settings", "premoving_enabled", enabled)

static func save_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	_save_value("settings", "sound_enabled", enabled)

static func save_has_inspected_piece() -> void:
	has_inspected_piece = true
	_save_value("hints", "has_inspected_piece", true)

static func save_has_inspected_tile() -> void:
	if has_inspected_tile:
		return
	has_inspected_tile = true
	_save_value("hints", "has_inspected_tile", true)

static func save_inspected_piece(piece_name: String) -> void:
	if inspected_pieces.has(piece_name):
		return
	inspected_pieces.append(piece_name)
	_save_value("hints", "inspected_pieces", inspected_pieces)

static func save_knows_promotion() -> void:
	if knows_promotion:
		return
	knows_promotion = true
	_save_value("hints", "knows_promotion", true)

## Go through Telemetry.set_sharing() instead, which also discards unsent data
static func save_share_data(enabled: bool) -> void:
	share_data = enabled
	asked_to_share_data = true
	_save_value("settings", "share_data", enabled)

static func _save_value(section: String, key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(section, key, value)
	config.save(SETTINGS_PATH)
