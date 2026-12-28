class_name TilesGenerator

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const MIN_ROWS := 8
## How much of its bounding box a board fills. Lower is more ragged.
const MIN_FILL := 0.7
const MAX_FILL := 0.85
## Higher values make smoother boards with fewer holes
const COMPACTNESS := 1.5

static func generate_board(num_pieces: int) -> Board:
	var empty := randf_range(Config.min_empty_squares, Config.max_empty_squares)
	var num_tiles := maxi(ceili(num_pieces / (1.0 - empty)), Config.min_tiles)
	var area := num_tiles / randf_range(MIN_FILL, MAX_FILL)
	var size := Config.max_board_size
	var rows := clampi(ceili(sqrt(area * 1.15)), MIN_ROWS, size)
	var cols := clampi(ceili(area / rows), 1, size)
	return _board_from(_grow(Vector2i(cols, rows), num_tiles, false))

## Boss boards use the whole grid and are mirrored both ways
static func generate_boss_board(num_pieces: int) -> Board:
	var num_tiles := maxi(ceili(num_pieces / (1.0 - Config.boss_empty_squares)), Config.boss_min_tiles)
	return _board_from(_grow(Vector2i.ONE * Config.boss_max_board_size, num_tiles, true))

## Treats the grid as a graph. Lays a path from the top row to the bottom one,
## then keeps adding a random neighbour of the board until it has enough tiles.
## The result is always connected and always reaches both ends.
static func _grow(size: Vector2i, num_tiles: int, mirrored: bool) -> Array[Vector2i]:
	num_tiles = mini(num_tiles, int(size.x * size.y * MAX_FILL))
	var tiles: Dictionary[Vector2i, bool] = {}
	# Maps each empty square next to the board to its number of neighbouring tiles
	var frontier: Dictionary[Vector2i, int] = {}

	for pos in _path_between_ends(size, mirrored):
		_add_tile(pos, size, mirrored, tiles, frontier)
	while tiles.size() < num_tiles:
		_add_tile(_pick_from_frontier(frontier), size, mirrored, tiles, frontier)
	return tiles.keys()

static func _add_tile(pos: Vector2i, size: Vector2i, mirrored: bool, tiles: Dictionary[Vector2i, bool], frontier: Dictionary[Vector2i, int]) -> void:
	var copies: Array[Vector2i] = [pos]
	if mirrored:
		var opposite := size - Vector2i.ONE - pos
		copies.append_array([Vector2i(opposite.x, pos.y), Vector2i(pos.x, opposite.y), opposite])
	for copy in copies:
		if tiles.has(copy):
			continue
		tiles[copy] = true
		frontier.erase(copy)
		for dir in DIRECTIONS:
			var neighbour := copy + dir
			if Rect2i(Vector2i.ZERO, size).has_point(neighbour) and not tiles.has(neighbour):
				frontier[neighbour] = frontier.get(neighbour, 0) + 1

static func _pick_from_frontier(frontier: Dictionary[Vector2i, int]) -> Vector2i:
	var total := 0.0
	for pos in frontier:
		total += pow(frontier[pos], COMPACTNESS)
	var roll := randf() * total
	for pos in frontier:
		roll -= pow(frontier[pos], COMPACTNESS)
		if roll <= 0.0:
			return pos
	return frontier.keys().back()

## A random walk down the grid, widened at each end so kings don't start in a dead end.
## On mirrored boards it stops at the middle, where it meets its own reflections.
static func _path_between_ends(size: Vector2i, mirrored: bool) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var last := (size + Vector2i.ONE) / 2 - Vector2i.ONE if mirrored else size - Vector2i.ONE
	# Mirrored paths go down the middle, or the board splits into two towers
	var min_x := last.x if mirrored else 1
	var max_x := last.x if mirrored else last.x - 1
	var x := randi_range(min_x, max_x)
	path.append_array([Vector2i(x - 1, 0), Vector2i(x + 1, 0)])
	for y in last.y + 1:
		path.append(Vector2i(x, y))
		var next_x := clampi(x + randi_range(-2, 2), min_x, max_x)
		while x != next_x:
			x += signi(next_x - x)
			path.append(Vector2i(x, y))
	if not mirrored:
		path.append_array([Vector2i(x - 1, last.y), Vector2i(x + 1, last.y)])
	return path

static func _board_from(positions: Array[Vector2i]) -> Board:
	# Center the board on the grid
	var bounds := Rect2i(positions[0], Vector2i.ZERO)
	for pos in positions:
		bounds = bounds.expand(pos)
	var offset := (Vector2i.ONE * (Config.max_board_size - 1) - bounds.size) / 2 - bounds.position
	var centered: Array[Vector2i] = []
	for pos in positions:
		centered.append(pos + offset)
	var board := Board.new()
	board.tile_map.set_tiles(centered)
	return board

static func generate_classic_board() -> Board:
	var board := Board.new()
	var positions: Array[Vector2i] = []
	for y in range(8):
		for x in range(8):
			positions.append(Vector2i(x, y))
	board.tile_map.set_tiles(positions)
	return board
