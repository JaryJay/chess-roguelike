class_name Main extends Node2D

const PRIVACY_POLICY_URL := "https://jaryjay.github.io/chess-roguelike/privacy/"

@onready var version_label: Label = $UI/Control/VersionLabel

func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	version_label.text = "v%s" % version
	Config.load_config()
	Settings.load_user_settings()
	PieceRules.load_pieces()
	Rewards.load_rewards()
	Bosses.load_bosses()

func _on_new_game_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")

func _on_classic_game_button_pressed() -> void:
	var game: Game = load("res://frontend/game.tscn").instantiate()
	get_tree().root.add_child(game)
	var setup := GameSetup.new()
	setup.difficulty = Config.difficulties[-1]
	setup.classic_mode = true
	game.init_with_game_setup(setup)
	queue_free()

func _on_privacy_button_pressed() -> void:
	OS.shell_open(PRIVACY_POLICY_URL)

func _on_exit_button_pressed() -> void:
	get_tree().quit()

