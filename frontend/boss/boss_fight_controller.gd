class_name BossFightController extends Node

const BLUNDER_THRESHOLD := 1.5
const DIALOGUE_COOLDOWN := 8.0
const REACTIONS := {
	"game_start": &"laugh",
	"game_win": &"laugh",
	"player_loses_piece": &"laugh",
	"player_blunders": &"laugh",
	"player_in_check": &"laugh",
	"ai_loses_piece": &"frustrated",
	"ai_in_check": &"frustrated",
	"ai_blunders": &"frustrated",
}

var boss_face: BossFaceNode
var _boss_data: Bosses.BossData
var _board_node: BoardNode
var _ai_thread: AIThread

var _pre_player_eval: float = 0.0
var _pre_ai_eval: float = 0.0
var _last_said_at: float = -INF
var _ai: ABSearchAIV5

func setup(boss_data: Bosses.BossData, board_node: BoardNode, ai_thread: AIThread, face: BossFaceNode) -> void:
	_boss_data = boss_data
	_board_node = board_node
	_ai_thread = ai_thread
	boss_face = face
	_ai = ABSearchAIV5.new()

	board_node.move_performed.connect(_on_move_performed)
	board_node.game_over.connect(_on_game_over)
	board_node.boss_checkmate_complete.connect(_on_boss_checkmate_complete)
	ai_thread.move_found.connect(_on_ai_move_found)

	boss_face.setup(boss_data)
	_say("game_start", true)

func _on_ai_move_found(_move: Move, evaluation: float) -> void:
	_pre_player_eval = evaluation

func _on_move_performed(mover_team: Team, move: Move, board_after: Board) -> void:
	if mover_team == Team.PLAYER:
		_handle_player_move(move, board_after)
	else:
		_handle_ai_move(move, board_after)

func _handle_player_move(move: Move, board_after: Board) -> void:
	# Check blunder: compare shallow eval now vs what AI expected
	var post_eval := _ai.evaluate(board_after)
	if post_eval < _pre_player_eval - BLUNDER_THRESHOLD:
		_say("player_blunders")
		return

	if move.is_capture():
		_say("ai_loses_piece")
		return

	if board_after.is_team_in_check(Team.ENEMY_AI):
		_say("ai_in_check")

func _handle_ai_move(move: Move, board_after: Board) -> void:
	# Detect AI blunder: compare eval before AI moved vs after
	var post_eval := _ai.evaluate(board_after)
	if post_eval > _pre_ai_eval + BLUNDER_THRESHOLD and _pre_ai_eval != 0.0:
		_say("ai_blunders")
		_pre_ai_eval = post_eval
		return
	_pre_ai_eval = post_eval

	if move.is_capture():
		_say("player_loses_piece")
		return

	if board_after.is_team_in_check(Team.PLAYER):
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
	if REACTIONS.has(key):
		boss_face.react(REACTIONS[key])

	if not bypass_cooldown:
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_said_at < DIALOGUE_COOLDOWN:
			return
		_last_said_at = now

	if not _boss_data.dialogue.has(key):
		return
	var lines: Array = _boss_data.dialogue[key]
	if lines.is_empty():
		return
	boss_face.say(lines[randi() % lines.size()])
