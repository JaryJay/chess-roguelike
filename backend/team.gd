class_name Team extends Resource

static var PLAYER = Team.new(15)
static var ENEMY_AI = Team.new(20)

## Changes between fights, see Game._pick_side()
static var player_is_white := true

var _key: int

func _init(key: int) -> void:
	_key = key

func is_player() -> bool:
	return self == PLAYER

func is_enemy() -> bool:
	return self == ENEMY_AI

## The team that moves first
static func white() -> Team:
	return PLAYER if player_is_white else ENEMY_AI

func is_white() -> bool:
	return self == white()

func is_hostile_to(t: Team) -> bool:
	assert(t != null)
	return (is_player() and t.is_enemy()) or (is_enemy() && t.is_player())

func opponent() -> Team:
	return ENEMY_AI if is_player() else PLAYER

func _to_string() -> String:
	return "Player" if is_player() else "Enemy AI"

func hash() -> int:
	return _key
