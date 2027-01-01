@tool
extends EditorPlugin

# Changed from the original (v3.4.0):
# - The GDScript wrappers and their autoload are left out, since PlayGamesStore uses the singleton.
# - Nothing is added to builds until the export preset has a game ID. The manifest would refer to a
#   missing string without one, which fails the build.
# - The game ID is written to where Godot 4.8 keeps its resources.
# - It does nothing during iOS exports, where it used to fail.

var _export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
	_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
	_export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
	var _plugin_name = &"GodotPlayGameServices"

	func _has_game_id() -> bool:
		# Null on other platforms, which don't have the option
		var id = get_option("godot_play_game_services/game_id")
		return id is String and id != ""

	func _supports_platform(platform):
		if platform is EditorExportPlatformAndroid:
			return true
		return false


	func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
		if not _supports_platform(get_export_platform()):
			return
		var id = get_option("godot_play_game_services/game_id")
		if not _has_game_id():
			print("[%s] Left out, since [Project > Export > Android > godot_play_game_services/game_id] is empty." % _plugin_name)
			return

		var file := FileAccess.open("res://android/build/dataLib/src/main/res/values/game_services.xml", FileAccess.WRITE)
		file.store_string("<?xml version=\"1.0\" encoding=\"utf-8\"?><resources><string translatable=\"false\" name=\"game_services_project_id\">%s</string></resources>" % id)

		print("[{plugin_name}] added game-id {id}".format({"plugin_name": _plugin_name, "id": id}))

	func _get_android_libraries(platform, debug):
		if not _has_game_id():
			return PackedStringArray()
		if debug:
			return PackedStringArray([_plugin_name + "/bin/debug/" + _plugin_name + "-debug.aar"])
		else:
			return PackedStringArray([_plugin_name + "/bin/release/" + _plugin_name + "-release.aar"])

	func _get_android_dependencies(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not _supports_platform(platform) or not _has_game_id():
			return PackedStringArray()

		return PackedStringArray([
			"com.google.code.gson:gson:2.11.0",
			"com.google.android.gms:play-services-games-v2:21.0.0"
			])

	func _get_android_manifest_application_element_contents(platform: EditorExportPlatform, debug: bool) -> String:
		if not _supports_platform(platform) or not _has_game_id():
			return ""

		return "<meta-data android:name=\"com.google.android.gms.games.APP_ID\" android:value=\"@string/game_services_project_id\"/>"

	func _get_name():
		return _plugin_name

	func _get_export_options(platform: EditorExportPlatform) -> Array[Dictionary]:
		var options: Array[Dictionary] = []

		if platform.get_os_name() != "Android":
			return options

		# exposes game id within game's export settings.
		options.append({
			"option": {
				"name": "godot_play_game_services/game_id",
				"type": TYPE_STRING,
				"hint": "",
				"hint_string": "google play services game id."
			},
			"default_value": ""
		})
		return options
