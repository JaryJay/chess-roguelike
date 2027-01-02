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
## Lets the piece land before the sound that announces check
const CHECK_GAP := 0.09
const GAME_OVER_GAP := 0.45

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

## `distance` is how far the piece still has to slide
func play_move(distance: float, is_capture: bool, is_promotion: bool, is_check: bool) -> void:
	var landing := 0.0 if distance < DROPPED_DISTANCE else LANDING_TIME
	play(&"capture" if is_capture else &"move", landing)
	if is_promotion:
		play(&"promotion", landing)
	if is_check:
		play(&"check", landing + CHECK_GAP)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(play.bind(&"button"))
