class_name TilesGenerator

const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
## How much of its outline a board fills. Lower is more ragged.
const MIN_FILL := 0.8
const MAX_FILL := 0.95
## Higher values make smoother boards with fewer holes
const COMPACTNESS := 1.5
## How much less likely a square is to be added for each step it is outside the outline
const OUTSIDE_FALLOFF := 0.1
## Boards get extra rows instead of becoming wider than this
const MAX_COLS_PER_ROW := 1.4
const MIN_COLS := 5

static func generate_board(num_pieces: int) -> Board:
	var empty := randf_range(Config.min_empty_squares, Config.max_empty_squares)
	var num_tiles := maxi(ceili(num_pieces / (1.0 - empty)), Config.min_tiles)
	var middle_width := _random_middle_width()
	var fill := randf_range(MIN_FILL, MAX_FILL)
	var rows := randi_range(Config.min_rows, Config.max_rows)
	var outline := _outline(rows, middle_width)
	var cols := _cols_for(num_tiles, outline, fill)
	while rows < Config.max_board_size and cols > rows * MAX_COLS_PER_ROW:
		rows += 1
		outline = _outline(rows, middle_width)
		cols = _cols_for(num_tiles, outline, fill)
	return _board_from(_grow(mini(cols, Config.max_board_size), outline, num_tiles, false))

## Boss boards are mirrored both ways, with an even number of rows and columns to line up with the center of the grid
static func generate_boss_board(num_pieces: int) -> Board:
	var num_tiles := maxi(ceili(num_pieces / (1.0 - Config.boss_empty_squares)), Config.boss_min_tiles)
	var rows := randi_range(ceili(Config.boss_min_rows / 2.0), Config.max_board_size / 2) * 2
	while rows < Config.max_board_size and num_tiles > int(rows * Config.max_board_size * MAX_FILL):
		rows += 2
	var outline := _outline(rows, _random_middle_width())
	var cols := _cols_for(num_tiles, outline, randf_range(MIN_FILL, MAX_FILL))
	cols += cols % 2
	return _board_from(_grow(mini(cols, Config.max_board_size), outline, num_tiles, true))

## Picks evenly on a log scale, so that 0.5 and 2 are equally far from 1
static func _random_middle_width() -> float:
	return exp(randf_range(log(Config.min_middle_width), log(Config.max_middle_width)))

## The width of each row, as a share of the widest one. Curves smoothly from the ends to the middle.
static func _outline(rows: int, middle_width: float) -> Array[float]:
	var widest := maxf(middle_width, 1.0)
	var outline: Array[float] = []
	for y in rows:
		var from_middle := absf(2.0 * y / (rows - 1) - 1.0)
		outline.append(lerpf(middle_width, 1.0, from_middle * from_middle) / widest)
	return outline

static func _cols_for(num_tiles: int, outline: Array[float], fill: float) -> int:
	var total: float = outline.reduce(func(sum: float, width: float): return sum + width, 0.0)
	return maxi(ceili(num_tiles / (total * fill)), MIN_COLS)

## Treats the grid as a graph. Lays a path from the top row to the bottom one,
## then keeps adding a random neighbour of the board until it has enough tiles.
## The result is always connected and always reaches both ends.
static func _grow(cols: int, outline: Array[float], num_tiles: int, mirrored: bool) -> Array[Vector2i]:
	var size := Vector2i(cols, outline.size())
	num_tiles = mini(num_tiles, int(size.x * size.y * MAX_FILL))
	var tiles: Dictionary[Vector2i, bool] = {}
	# Maps each empty square next to the board to its number of neighbouring tiles
	var frontier: Dictionary[Vector2i, int] = {}

	for pos in _path_between_ends(size, outline, mirrored):
		_add_tile(pos, size, mirrored, tiles, frontier)
	while tiles.size() < num_tiles:
		_add_tile(_pick_from_frontier(frontier, size, outline), size, mirrored, tiles, frontier)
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

static func _pick_from_frontier(frontier: Dictionary[Vector2i, int], size: Vector2i, outline: Array[float]) -> Vector2i:
	var weights: Array[float] = []
	var total := 0.0
	for pos in frontier:
		var steps_outside := maxf(absf(pos.x - (size.x - 1) * 0.5) - (size.x * outline[pos.y] - 1) * 0.5, 0.0)
		weights.append(pow(frontier[pos], COMPACTNESS) * pow(OUTSIDE_FALLOFF, steps_outside))
		total += weights[-1]
	var roll := randf() * total
	var i := 0
	for pos in frontier:
		roll -= weights[i]
		if roll <= 0.0:
			return pos
		i += 1
	return frontier.keys().back()

## A random walk down the grid, three squares wide so that no part of the board is a tight squeeze.
## On mirrored boards it stops at the middle, where it meets its own reflections.
static func _path_between_ends(size: Vector2i, outline: Array[float], mirrored: bool) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	# Mirrored paths go down the middle, or the board splits into two towers
	if mirrored:
		var middle := (size + Vector2i.ONE) / 2 - Vector2i.ONE
		for y in middle.y + 1:
			path.append_array([Vector2i(middle.x - 1, y), Vector2i(middle.x, y)])
		return path
	
	var x := _step_inside(randi_range(1, size.x - 2), size.x, outline[0])
	for y in size.y:
		# Covers where the next row starts too, so that the rows overlap fully
		var next_x := x
		if y < size.y - 1:
			next_x = _step_inside(x + randi_range(-1, 1), size.x, outline[y + 1])
		for path_x in range(mini(x, next_x) - 1, maxi(x, next_x) + 2):
			path.append(Vector2i(path_x, y))
		x = next_x
	return path

## Keeps the path off the edges of the outline
static func _step_inside(x: int, cols: int, width: float) -> int:
	var margin := clampi(roundi(cols * (1.0 - width) * 0.5) + 1, 1, (cols - 1) / 2)
	return clampi(x, margin, cols - 1 - margin)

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
