extends Node

## Plays the sound effects. Each sound is a few recordings of the same thing, so that repeats don't
## sound identical.
##
## The files are assets/audio/<name>_<number>.wav, numbered from 1.

## How many recordings each sound has
const VARIANTS: Dictionary[StringName, int] = {
	&"move": 4,
	&"capture": 3,
	&"check": 2,
	&"promotion": 1,
	&"win": 1,
	&"loss": 1,
	&"button": 2,
	&"reward": 1,
}
## Played on top of each other when moves come quickly, instead of cutting off
const POLYPHONY := 4
const PITCH_VARIATION := 1.04
## When a moving piece looks like it touches its square
const LANDING_TIME := 0.12
## A piece dropped this close to its square is already there
const DROPPED_DISTANCE := 12.0
## When a beaten boss hits the board
const BOSS_TOPPLE_TIME := 1.1
## For buttons that move a piece, which makes its own sound
const SILENT_GROUP := &"silent_buttons"

signal played(sound: StringName)

var _players: Dictionary[StringName, AudioStreamPlayer] = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sound: StringName in VARIANTS:
		var stream := AudioStreamRandomizer.new()
		stream.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		stream.random_pitch = PITCH_VARIATION
		for i in VARIANTS[sound]:
			stream.add_stream(-1, load("res://assets/audio/%s_%d.wav" % [sound, i + 1]))
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.max_polyphony = POLYPHONY
		add_child(player)
		_players[sound] = player
	get_tree().node_added.connect(_on_node_added)

func play(sound: StringName, delay: float = 0.0, pitch: float = 1.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if not Settings.sound_enabled:
		return
	_players[sound].pitch_scale = pitch
	_players[sound].play()
	played.emit(sound)

## Plays one sound for a whole move, picked by the most important thing that it did.
## `distance` is how far the piece still has to slide, and `board` is how things stand after it.
func play_move(distance: float, is_capture: bool, is_promotion: bool, board: Board, is_boss_fight := false) -> void:
	var sound := &"move"
	var result := board.get_match_result()
	# A beaten boss gets the winning sound later, as it topples
	if result == Match.Result.WIN and not is_boss_fight:
		sound = &"win"
	elif result == Match.Result.LOSE:
		sound = &"loss"
	elif board.is_team_in_check(board.team_to_move):
		sound = &"check"
	elif is_promotion:
		sound = &"promotion"
	elif is_capture:
		sound = &"capture"
	play(sound, 0.0 if distance < DROPPED_DISTANCE else LANDING_TIME)

func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.is_in_group(SILENT_GROUP):
		node.pressed.connect(play.bind(&"button"))
