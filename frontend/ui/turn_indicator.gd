class_name TurnIndicator extends Control

const WHITE_TEXTURE := preload("res://assets/ui/hourglass_white.png")
const BLACK_TEXTURE := preload("res://assets/ui/hourglass_black.png")
const SLIDE_TIME := 0.25
const ENEMY_TURN_OVER_TIME := 0.4
const ENEMY_PAUSE := 0.2
const PLAYER_TURN_OVER_TIME := 0.6
const PLAYER_PAUSE := 6.0

@onready var _icon: TextureRect = $Icon

var _team: Team = Team.PLAYER
var _move_tween: Tween
var _turn_over_tween: Tween

func _ready() -> void:
	resized.connect(_snap_to_side)

func show_turn(board: Board) -> void:
	var was_visible := visible
	visible = not board.is_match_over()
	_team = board.team_to_move
	_icon.texture = WHITE_TEXTURE if _team.is_white() else BLACK_TEXTURE
	if was_visible:
		_slide_to_side()
	else:
		_snap_to_side()
	_keep_turning_over()

## The enemy's side of the board is at the top, and the player's at the bottom
func _side_y() -> float:
	return 0.0 if _team.is_enemy() else size.y - _icon.size.y

func _snap_to_side() -> void:
	if _move_tween:
		_move_tween.kill()
	_icon.scale = Vector2.ONE
	_icon.rotation = 0.0
	_icon.position.y = _side_y()

func _slide_to_side() -> void:
	if _move_tween:
		_move_tween.kill()
	_icon.scale = Vector2.ONE * 1.25
	_move_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(_icon, "position:y", _side_y(), SLIDE_TIME).set_trans(Tween.TRANS_CUBIC)
	_move_tween.tween_property(_icon, "scale", Vector2.ONE, SLIDE_TIME).set_trans(Tween.TRANS_BACK)
	if _team.is_player():
		# The enemy's move can interrupt a turn-over halfway
		_move_tween.tween_property(_icon, "rotation", 0.0, SLIDE_TIME).set_trans(Tween.TRANS_CUBIC)

## Constantly while the enemy thinks, and only now and then while waiting for the player
func _keep_turning_over() -> void:
	if _turn_over_tween:
		_turn_over_tween.kill()
	if not visible:
		return
	_turn_over_tween = create_tween().set_loops()
	if _team.is_enemy():
		_add_turn_over(ENEMY_TURN_OVER_TIME)
		_turn_over_tween.tween_interval(ENEMY_PAUSE)
	else:
		_turn_over_tween.tween_interval(PLAYER_PAUSE)
		_add_turn_over(PLAYER_TURN_OVER_TIME)

# Starts upside down and ends upright, so that the sand never rests on the ceiling
func _add_turn_over(duration: float) -> void:
	_turn_over_tween.tween_property(_icon, "rotation", 0.0, duration).from(-PI) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
