class_name BoardTileMap

## Pawns only promote at dead ends this close to the far edge
const PROMOTION_ZONE_ROWS := 3

var _tiles: Array[Array]
var _cached_tile_count := 0
var _min_row := 0
var _max_row := 0

func get_all_tiles() -> Array[Vector2i]:
	var all_tiles: Array[Vector2i] = []
	
	for y in _tiles.size():
		for x in _tiles[y].size():
			var pos := Vector2i(x, y)
			if has_tile(pos):
				all_tiles.append(pos)
	
	return all_tiles

func set_tiles(tile_positions: Array[Vector2i]) -> void:
	_tiles.resize(Config.max_board_size)
	for y in _tiles.size():
		_tiles[y] = []
		_tiles[y].resize(Config.max_board_size)
		_tiles[y].fill(false)

	_min_row = Config.max_board_size
	_max_row = 0
	for tile_pos: Vector2i in tile_positions:
		_tiles[tile_pos.y][tile_pos.x] = true
		_cached_tile_count += 1
		_min_row = mini(_min_row, tile_pos.y)
		_max_row = maxi(_max_row, tile_pos.y)
	assert(num_tiles() == tile_positions.size())

func forward_y(team: Team) -> int:
	return -1 if team.is_player() else 1

func is_dead_end(pos: Vector2i, team: Team) -> bool:
	return !has_tile(pos + Vector2i(0, forward_y(team)))

func is_promotion_tile(pos: Vector2i, team: Team) -> bool:
	return is_dead_end(pos, team) and rows_to_far_edge(pos, team) < PROMOTION_ZONE_ROWS

func rows_to_far_edge(pos: Vector2i, team: Team) -> int:
	return pos.y - _min_row if team.is_player() else _max_row - pos.y

## How many tiles there are straight ahead before a hole or the edge
func runway(pos: Vector2i, team: Team) -> int:
	var steps := 0
	while not is_dead_end(pos, team):
		pos.y += forward_y(team)
		steps += 1
	return steps

func has_tile(coord: Vector2i) -> bool:
	if coord.x < 0 or coord.x >= Config.max_board_size or coord.y < 0 or coord.y >= Config.max_board_size:
		return false
	return _tiles[coord.y][coord.x]

func num_tiles() -> int:
	return _cached_tile_count
