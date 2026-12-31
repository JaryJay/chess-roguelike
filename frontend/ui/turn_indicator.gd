class_name TurnIndicator extends Control

const WHITE_TEXTURE := preload("res://assets/ui/hourglass_white.png")
const BLACK_TEXTURE := preload("res://assets/ui/hourglass_black.png")
const APPEAR_TIME := 0.3
const DISAPPEAR_TIME := 0.15
const HIDDEN_SCALE := Vector2.ONE * 0.5
const ENEMY_TURN_OVER_TIME := 0.4
const ENEMY_PAUSE := 0.2
const PLAYER_TURN_OVER_TIME := 0.6
const PLAYER_PAUSE := 6.0
const BOTTOM_OFFSET := -90.0
const BOTTOM_OFFSET_ABOVE_RELICS := -164.0

@onready var _enemy_icon: TextureRect = $EnemyIcon
@onready var _player_icon: TextureRect = $PlayerIcon

var _swap_tween: Tween
var _turn_over_tween: Tween

func show_turn(board: Board) -> void:
	if not visible:
		_set_hidden(_enemy_icon)
		_set_hidden(_player_icon)
	visible = not board.is_match_over()
	_enemy_icon.texture = WHITE_TEXTURE if Team.ENEMY_AI.is_white() else BLACK_TEXTURE
	_player_icon.texture = WHITE_TEXTURE if Team.PLAYER.is_white() else BLACK_TEXTURE
	if board.team_to_move.is_enemy():
		_swap(_player_icon, _enemy_icon)
		_keep_turning_over(_enemy_icon, ENEMY_PAUSE, ENEMY_TURN_OVER_TIME)
	else:
		_swap(_enemy_icon, _player_icon)
		_keep_turning_over(_player_icon, PLAYER_PAUSE, PLAYER_TURN_OVER_TIME)

func make_room_for_relics(has_relics: bool) -> void:
	offset_bottom = BOTTOM_OFFSET_ABOVE_RELICS if has_relics else BOTTOM_OFFSET

func _set_hidden(icon: TextureRect) -> void:
	icon.modulate.a = 0.0
	icon.scale = HIDDEN_SCALE

func _swap(old_icon: TextureRect, new_icon: TextureRect) -> void:
	if _swap_tween:
		_swap_tween.kill()
	new_icon.rotation = 0.0
	_swap_tween = create_tween().set_parallel()
	_swap_tween.tween_property(old_icon, "modulate:a", 0.0, DISAPPEAR_TIME)
	_swap_tween.tween_property(old_icon, "scale", HIDDEN_SCALE, DISAPPEAR_TIME)
	_swap_tween.tween_property(new_icon, "modulate:a", 1.0, DISAPPEAR_TIME)
	_swap_tween.tween_property(new_icon, "scale", Vector2.ONE, APPEAR_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# Starts upside down and ends upright, so that the sand never rests on the ceiling
func _keep_turning_over(icon: TextureRect, pause: float, duration: float) -> void:
	if _turn_over_tween:
		_turn_over_tween.kill()
	_turn_over_tween = create_tween().set_loops()
	_turn_over_tween.tween_interval(pause)
	_turn_over_tween.tween_property(icon, "rotation", 0.0, duration).from(-PI) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
