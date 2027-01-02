class_name Main extends Node2D

const PRIVACY_POLICY_URL := "https://jaryjay.github.io/chess-roguelike/privacy/"

@onready var version_label: Label = $UI/Control/VersionLabel
@onready var continue_button: Button = $UI/Control/VBoxContainer/ContinueButton
@onready var new_game_button: Button = $UI/Control/VBoxContainer/NewGameButton
@onready var abandon_modal: Control = $UI/AbandonModal
@onready var classic_modal: Control = $UI/ClassicModal
@onready var classic_difficulties: Control = %ClassicDifficulties
@onready var settings_button: GearButton = $UI/Control/SettingsButton
@onready var settings_menu: SettingsMenu = $SettingsMenu

var _save: RunSave
## What to do once the player agrees to lose the saved run
var _after_abandon: Callable

func _ready() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	version_label.text = "v%s" % version
	# Players can come back here from other screens
	if not Config.loaded:
		Config.load_config()
		Settings.load_user_settings()
		PieceRules.load_pieces()
		Rewards.load_rewards()
		RelicLibrary.load_relics()
		Bosses.load_bosses()
		AchievementLibrary.load_achievements()
		Achievements.start()
	_save = RunSave.read()
	continue_button.visible = _save != null
	new_game_button.theme_type_variation = &"" if _save else &"PrimaryButton"
	for menu: Node in [abandon_modal, classic_modal, settings_menu]:
		menu.visibility_changed.connect(_update_settings_button)
	_add_classic_difficulties()
	Telemetry.flush()

# The menus don't cover the whole screen, so the gear would stick out from behind them
func _update_settings_button() -> void:
	settings_button.visible = not (abandon_modal.visible or classic_modal.visible or settings_menu.visible)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("open_settings"):
		return
	for modal: Control in [abandon_modal, classic_modal]:
		if modal.visible:
			modal.hide()
			get_viewport().set_input_as_handled()
			return

func _add_classic_difficulties() -> void:
	for difficulty in Config.difficulties:
		var button := Button.new()
		button.text = difficulty.display_name
		button.pressed.connect(func(): _confirm_abandon(_start_classic_game.bind(difficulty)))
		classic_difficulties.add_child(button)

func _on_continue_button_pressed() -> void:
	_add_game().init_with_save(_save)
	queue_free()

func _on_new_game_button_pressed() -> void:
	_confirm_abandon(_create_new_game)

func _on_classic_game_button_pressed() -> void:
	classic_modal.show()

func _on_classic_back_button_pressed() -> void:
	classic_modal.hide()

func _confirm_abandon(action: Callable) -> void:
	if not _save:
		action.call()
		return
	_after_abandon = action
	abandon_modal.show()

func _on_abandon_button_pressed() -> void:
	_after_abandon.call()

func _on_keep_button_pressed() -> void:
	abandon_modal.hide()

func _create_new_game() -> void:
	get_tree().change_scene_to_file("res://frontend/ui/game_creation.tscn")

func _start_classic_game(difficulty: Difficulty) -> void:
	var setup := GameSetup.new()
	setup.difficulty = difficulty
	setup.classic_mode = true
	_add_game().init_with_game_setup(setup)
	queue_free()

func _add_game() -> Game:
	var game: Game = load("res://frontend/game.tscn").instantiate()
	get_tree().root.add_child(game)
	return game

func _on_privacy_button_pressed() -> void:
	OS.shell_open(PRIVACY_POLICY_URL)

func _on_credits_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/credits/credits_screen.tscn")

func _on_replays_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/replay/replays_screen.tscn")

func _on_history_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/history/run_history_screen.tscn")

func _on_achievements_button_pressed() -> void:
	get_tree().change_scene_to_file("res://frontend/achievements/achievements_screen.tscn")

func _on_exit_button_pressed() -> void:
	get_tree().quit()

