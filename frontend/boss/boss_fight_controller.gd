class_name BossFightController extends Node

const BLUNDER_THRESHOLD := 1.5
const DIALOGUE_COOLDOWN := 8.0
## Losing anything worth less than a knight doesn't bother the boss
const MIN_WORTH_TO_MIND := 3.0
const REACTIONS := {
	"game_start": &"laugh",
	"game_win": &"laugh",
	"player_loses_piece": &"laugh",
	"player_blunders": &"laugh",
	"player_in_check": &"laugh",
	"ai_loses_piece": &"frustrated",
}

var boss_face: BossFaceNode
var _boss_data: Bosses.BossData
var _board_node: BoardNode
var _ai_thread: AIThread

var _previous_eval: float = NAN
var _last_said_at: float = -INF

func setup(boss_data: Bosses.BossData, board_node: BoardNode, ai_thread: AIThread, face: BossFaceNode) -> void:
	_boss_data = boss_data
	_board_node = board_node
	_ai_thread = ai_thread
	boss_face = face
	_previous_eval = NAN
	_last_said_at = -INF

	board_node.move_performed.connect(_on_move_performed)
	board_node.game_over.connect(_on_game_over)
	board_node.boss_checkmate_complete.connect(_on_boss_checkmate_complete)
	ai_thread.move_found.connect(_on_ai_move_found)

	board_node.boss_intro_finished.connect(_say.bind("game_start", true))
	boss_face.setup(boss_data)

## For when the position changes without anyone moving
func forget_evaluation() -> void:
	_previous_eval = NAN

# Search results are only comparable with each other, so blunders are judged from one AI turn to
# the next. Positive favours the player.
func _on_ai_move_found(_move: Move, evaluation: float) -> void:
	var change := evaluation - _previous_eval
	_previous_eval = evaluation
	if _board_node.b.is_match_over():
		return
	if change < -BLUNDER_THRESHOLD:
		_say("player_blunders")
	elif change > BLUNDER_THRESHOLD:
		_say("ai_blunders")

func _on_move_performed(mover_team: Team, move: Move, board_after: Board) -> void:
	if mover_team == Team.PLAYER:
		_handle_player_move(move, board_after)
	else:
		# Deferred so a blunder line, decided right after this, takes priority
		_handle_ai_move.call_deferred(move, board_after)

func _handle_player_move(move: Move, board_after: Board) -> void:
	if _captured_worth(move, board_after) >= MIN_WORTH_TO_MIND:
		_say("ai_loses_piece")
	elif board_after.is_team_in_check(Team.ENEMY_AI):
		_say("ai_in_check")

func _captured_worth(move: Move, board_after: Board) -> float:
	# En passant only captures pawns, and lands on an empty square
	if not move.is_capture() or move.is_en_passant():
		return 0.0
	return board_after.previous_boards[0].piece_map.get_piece(move.to).get_worth()

func _handle_ai_move(move: Move, board_after: Board) -> void:
	if board_after.is_match_over():
		return
	if move.is_capture():
		_say("player_loses_piece")
	elif board_after.is_team_in_check(Team.PLAYER):
		_say("player_in_check")

func _on_game_over(result: Match.Result) -> void:
	match result:
		Match.Result.WIN:
			boss_face.react(&"frustrated") # The line waits for the checkmate animation
		Match.Result.LOSE:
			_say("game_win", true)
		Match.Result.DRAW_STALEMATE, Match.Result.DRAW_INSUFFICIENT_MATERIAL, Match.Result.DRAW_THREEFOLD_REPETITION:
			_say("game_draw", true)

func _on_boss_checkmate_complete() -> void:
	_say("game_lose", true)

func _say(key: String, bypass_cooldown: bool = false) -> void:
	if bypass_cooldown:
		boss_face.clear() # Start and end lines must not wait behind older ones
	else:
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_said_at < DIALOGUE_COOLDOWN:
			return
		_last_said_at = now

	if REACTIONS.has(key):
		boss_face.react(REACTIONS[key])

	if not _boss_data.dialogue.has(key):
		return
	var lines: Array = _boss_data.dialogue[key]
	if lines.is_empty():
		return
	boss_face.say(lines[randi() % lines.size()])
