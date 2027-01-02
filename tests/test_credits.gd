class_name TestCredits extends Node

## When run with the user arg --quit-after-tests the scene quits afterwards

const NOTICE_FOLDERS: Array[String] = ["res://addons", "res://assets/fonts", "res://ios/plugins"]

var _passed := 0
var _failed := 0
var _errors := ErrorCounter.new()

func _ready() -> void:
	OS.add_logger(_errors)
	test_every_entry_has_a_notice()
	test_engine_licenses()
	test_bundled_notices()
	test_platforms()
	test_splitting()
	OS.remove_logger(_errors)
	_check(_errors.errors.is_empty(), "no script errors", ", ".join(_errors.errors))

	print("TestCredits: %d passed, %d failed" % [_passed, _failed])
	if "--quit-after-tests" in OS.get_cmdline_user_args():
		get_tree().quit(1 if _failed > 0 else 0)

func test_every_entry_has_a_notice() -> void:
	for entry in Credits.load_entries():
		_check(not entry.section.is_empty(), "%s is in a section" % entry.name)
		for leaf: Credits.Entry in entry.children if entry.children else [entry]:
			_check(leaf.notice.length() > 300 and not leaf.license.is_empty(), "%s has a notice" % leaf.name, leaf.notice)

func test_engine_licenses() -> void:
	var texts := Engine.get_license_info()
	for component: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in component["parts"]:
			for key in Credits.get_license_keys([part["license"]]):
				_check(texts.has(key), "%s: there is a text for %s" % [component["name"], key])

## Fails when a plugin or font is added or updated without running tools/build_licenses.py
func test_bundled_notices() -> void:
	var notices := Credits.load_entries().map(func(entry: Credits.Entry) -> String: return entry.notice)
	var files: Array[String] = []
	for folder in NOTICE_FOLDERS:
		_find_notices(folder, files)
	_check(files.size() >= 5, "finds the notices in the project", str(files))
	for file in files:
		var text := FileAccess.get_file_as_string(file)
		_check(notices.any(func(notice: String) -> bool: return text.strip_edges() == notice.strip_edges()), "%s is in the credits" % file)

func _find_notices(folder: String, files: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file == "LICENSE" or file.ends_with("OFL.txt"):
			files.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		_find_notices(folder.path_join(child), files)

func test_platforms() -> void:
	var names := {}
	for platform: String in ["Android", "iOS", "macOS"]:
		names[platform] = Credits.load_entries(platform).map(func(entry: Credits.Entry) -> String: return entry.name)
		for always: String in ["Godot Engine", "Inside Godot", "Godot Share", "Lilita One", "Nunito Sans"]:
			_check(always in names[platform], "%s lists %s" % [platform, always])
	_check("Google Play Services" in names["Android"] and "Godot iOS Plugins" not in names["Android"], "Android has its own libraries")
	_check("Godot iOS Plugins" in names["iOS"] and not names["iOS"].any(func(n: String) -> bool: return "Play" in n or "Android" in n), "iOS doesn't mention Google's", str(names["iOS"]))
	_check("Google Play Services" in names["macOS"] and "Godot iOS Plugins" in names["macOS"], "computers list everything")

func test_splitting() -> void:
	for entry in Credits.load_entries():
		for leaf: Credits.Entry in entry.children if entry.children else [entry]:
			var blocks := CreditsScreen.split_notice(leaf.notice)
			_check("\n\n".join(blocks) == leaf.notice, "%s is shown in full" % leaf.name)

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL %s: %s" % [label, detail])
