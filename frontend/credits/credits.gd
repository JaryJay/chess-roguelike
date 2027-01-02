class_name Credits extends RefCounted

## Everything the game is built with, and the license notices that have to come with it.
## Godot's are read from the engine, and the rest from a file that tools/build_licenses.py writes.

const PATH := "res://data/licenses.json"

class Entry extends RefCounted:
	var section: String = ""
	var name: String
	var license: String = ""
	## Lists more entries instead of a notice when it has any
	var children: Array[Entry] = []
	var notice: String = ""

## Leaves out what other platforms' builds use. Any platform without its own plugins gets everything.
static func load_entries(platform: String = OS.get_name()) -> Array[Entry]:
	var entries := _get_engine_entries()
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:
		push_error("Failed to load licenses.json")
		return entries
	for source: Dictionary in data["entries"]:
		var only_on: String = source["platform"]
		if only_on.is_empty() or only_on == platform or platform not in ["Android", "iOS"]:
			entries.append(_read_entry(source, data["texts"]))
	return entries

static func _read_entry(source: Dictionary, texts: Array) -> Entry:
	var entry := Entry.new()
	entry.section = source.get("section", "")
	entry.name = source["name"]
	entry.license = source.get("license", "")
	if source.has("text"):
		entry.notice = texts[int(source["text"])]
	if source.has("copyright"):
		entry.notice = "%s\n\n%s" % [source["copyright"], entry.notice]
	for child: Dictionary in source.get("children", []):
		entry.children.append(_read_entry(child, texts))
	return entry

static func _get_engine_entries() -> Array[Entry]:
	var godot := Entry.new()
	godot.section = "Engine"
	godot.name = "Godot Engine"
	godot.license = "MIT"
	godot.notice = Engine.get_license_text().strip_edges()
	var components := Entry.new()
	components.section = "Engine"
	components.name = "Inside Godot"
	for component: Dictionary in Engine.get_copyright_info():
		if component["name"] != godot.name:
			components.children.append(_read_component(component))
	return [godot, components]

static func _read_component(component: Dictionary) -> Entry:
	var entry := Entry.new()
	entry.name = component["name"]
	var copyrights: PackedStringArray = []
	var licenses: PackedStringArray = []
	for part: Dictionary in component["parts"]:
		for copyright: String in part["copyright"]:
			if "© " + copyright not in copyrights:
				copyrights.append("© " + copyright)
		if part["license"] not in licenses:
			licenses.append(part["license"])
	# Godot calls the MIT license by its other name
	entry.license = ", ".join(licenses).replace("Expat", "MIT")
	var texts: PackedStringArray = ["\n".join(copyrights)]
	var all_licenses := Engine.get_license_info()
	for license in get_license_keys(licenses):
		texts.append("%s\n\n%s" % [license.replace("Expat", "MIT"), all_licenses[license].strip_edges()])
	entry.notice = "\n\n\n".join(texts)
	return entry

## Splits names such as "Expat and Zlib" into the ones that Godot has a text for
static func get_license_keys(names: PackedStringArray) -> PackedStringArray:
	var keys: PackedStringArray = []
	for name in names:
		for key in name.replace(" or ", " and ").split(" and "):
			if key not in keys:
				keys.append(key)
	return keys
