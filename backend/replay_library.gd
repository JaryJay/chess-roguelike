class_name ReplayLibrary

## The games kept on this device, both the player's own and ones shared with them.
## Each is a file named after its contents, so the same game is never kept twice.

const EXTENSION := "json"

static var dir := "user://replays"

class Entry:
	var record: GameRecord
	## Whether someone else played it
	var shared := false
	var saved_at := 0

static func save(record: GameRecord, shared: bool) -> bool:
	# Pasting the code of your own game doesn't make it someone else's
	if has(record) and shared:
		return true
	DirAccess.make_dir_recursive_absolute(dir)
	var file := FileAccess.open(_path(record), FileAccess.WRITE)
	if file == null:
		push_error("Failed to save the replay: %s" % error_string(FileAccess.get_open_error()))
		return false
	return file.store_string(JSON.stringify({
		"code": record.to_code(),
		"shared": shared,
		"saved_at": int(Time.get_unix_time_from_system()),
	}))

static func has(record: GameRecord) -> bool:
	return FileAccess.file_exists(_path(record))

## Null if it isn't saved, or can't be read
static func find(record: GameRecord) -> Entry:
	return _read(_path(record))

static func delete(record: GameRecord) -> void:
	if has(record):
		DirAccess.remove_absolute(_path(record))

## Newest first
static func list() -> Array[Entry]:
	var entries: Array[Entry] = []
	if not DirAccess.dir_exists_absolute(dir):
		return entries
	for file_name in DirAccess.get_files_at(dir):
		if file_name.get_extension() != EXTENSION:
			continue
		var entry := _read(dir.path_join(file_name))
		if entry:
			entries.append(entry)
	entries.sort_custom(func(a: Entry, b: Entry): return a.saved_at > b.saved_at)
	return entries

static func _read(path: String) -> Entry:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return null
	var entry := Entry.new()
	entry.record = GameRecord.from_code(str(json.data.get("code", "")))
	entry.shared = json.data.get("shared", false) == true
	entry.saved_at = int(json.data.get("saved_at", 0))
	return entry if entry.record else null

static func _path(record: GameRecord) -> String:
	return dir.path_join("%s.%s" % [record.to_code().sha256_text().left(24), EXTENSION])
