extends Node

## Opens the reward screen with a sample army, without having to win a match.
## Press R to deal new cards.
##
## User args (after --):
##   --screenshots=<dir>  save PNGs of each stage of the screen to <dir>
##   --auto-pick          pick the first gamble card (or the first card) and quit when done

const ARMY: Array[String] = ["queen", "rook", "bishop", "knight", "pawn", "pawn", "pawn", "berolina"]

var _ui: RewardSelectUI
var _setup: GameSetup
var _screenshot_dir: String = ""

func _ready() -> void:
	Config.load_config()
	PieceRules.load_pieces()
	Rewards.load_rewards()

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			_screenshot_dir = arg.trim_prefix("--screenshots=")

	_ui = load("res://frontend/ui/rewards/reward_select_ui.tscn").instantiate()
	add_child(_ui)
	_ui.finished.connect(func() -> void: print("RewardSelectUI finished, army: ", _setup))
	_open()

	if "--auto-pick" in OS.get_cmdline_user_args():
		_auto_pick()

func _open() -> void:
	_setup = GameSetup.new()
	for piece_name in ARMY:
		_setup.piece_types.append(Piece.STRING_TO_TYPE[piece_name])
	_ui.open(_setup, Rewards.pick(_setup, 3))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		_open()

func _auto_pick() -> void:
	await get_tree().create_timer(1.5).timeout
	await _screenshot("1_dealt")

	var cards: Array[RewardCard] = []
	for child in _ui.find_child("Cards").get_children():
		if child is RewardCard and not child.is_queued_for_deletion():
			cards.append(child)
	var pick: RewardCard = cards[0]
	for card in cards:
		if card.reward.get_outcome_count() > 1:
			pick = card
			break
	print("Auto-picking: ", pick.reward.display_name)
	pick.chosen.emit(pick)

	var done := [false]
	_ui.finished.connect(func() -> void: done[0] = true)
	var frame := 2
	while not done[0]:
		await get_tree().create_timer(0.6).timeout
		if not done[0]:
			await _screenshot("%d_transition" % frame)
		frame += 1
	print("Done")
	get_tree().quit()

func _screenshot(stage: String) -> void:
	if _screenshot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := _screenshot_dir.path_join("%s.png" % stage)
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved ", path)
