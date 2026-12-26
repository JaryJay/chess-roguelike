class_name BoardPieceMap

var _pieces: Array[Piece] = []

var _lists_valid := false
var _all_pieces: Array[Piece] = []
var _player_pieces: Array[Piece] = []
var _enemy_pieces: Array[Piece] = []
var _player_king: Piece = null
var _enemy_king: Piece = null

func _init() -> void:
	_pieces.resize(Config.max_board_size * Config.max_board_size)

func get_piece(pos: Vector2i) -> Piece:
	assert(has_piece(pos))
	return _pieces[_index(pos)]

func remove_piece(pos: Vector2i) -> void:
	assert(has_piece(pos))
	_pieces[_index(pos)] = null
	_lists_valid = false

func put_piece(pos: Vector2i, piece: Piece) -> void:
	assert(!has_piece(pos))
	_pieces[_index(pos)] = piece
	piece.pos = pos
	_lists_valid = false

func has_piece(pos: Vector2i) -> bool:
	var board_size := Config.max_board_size
	if pos.x < 0 or pos.x >= board_size or pos.y < 0 or pos.y >= board_size:
		return false
	return _pieces[_index(pos)] != null

func get_king(team: Team) -> Piece:
	if !_lists_valid: _rebuild_lists()
	return _player_king if team == Team.PLAYER else _enemy_king

## The returned array is shared, do not modify it
func get_all_pieces() -> Array[Piece]:
	if !_lists_valid: _rebuild_lists()
	return _all_pieces

func size() -> int:
	return Config.max_board_size

## The returned array is shared, do not modify it
func get_team_pieces(team: Team) -> Array[Piece]:
	if !_lists_valid: _rebuild_lists()
	return _player_pieces if team == Team.PLAYER else _enemy_pieces

func duplicate() -> BoardPieceMap:
	var new_piece_map := BoardPieceMap.new()
	new_piece_map._pieces = _pieces.duplicate()
	return new_piece_map

func _index(pos: Vector2i) -> int:
	return pos.y * Config.max_board_size + pos.x

func _rebuild_lists() -> void:
	var all: Array[Piece] = []
	var player: Array[Piece] = []
	var enemy: Array[Piece] = []
	_player_king = null
	_enemy_king = null
	for piece in _pieces:
		if piece == null: continue
		all.append(piece)
		if piece.team == Team.PLAYER:
			player.append(piece)
			if piece.type == Piece.Type.KING: _player_king = piece
		else:
			enemy.append(piece)
			if piece.type == Piece.Type.KING: _enemy_king = piece
	_all_pieces = all
	_player_pieces = player
	_enemy_pieces = enemy
	_lists_valid = true
