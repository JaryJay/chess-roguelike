class_name BossTilesGenerator

static func generate_boss_board(retries: int = 10) -> Board:
	var size := Config.max_board_size
	# Rounded up so that odd sizes include the middle row and column
	var half := (size + 1) / 2
	var min_tiles := 40

	for _retry in retries:
		var quadrant := _generate_quadrant(half, size)
		var full := _reflect_quadrant(quadrant, size)
		var pruned := TilesGenerator.prune_positions(full)

		if pruned.size() >= min_tiles:
			var board := Board.new()
			board.tile_map.set_tiles(pruned)
			return board

		print("BossTilesGenerator: only %d tiles, retrying" % pruned.size())

	push_error("BossTilesGenerator: failed after %d retries" % retries)
	return Board.new()

static func _generate_quadrant(half: int, size: int) -> Array[Vector2i]:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.offset = Vector3(0.5, 0.5, 0.5)

	var positions: Array[Vector2i] = []
	var scale := Config.tile_generation_noise_scale
	var threshold := Config.tile_generation_threshold

	# The board center sits at the quadrant's bottom-right corner.
	# Suppress tiles far from center so the board forms an organic blob, not a filled rectangle.
	var center := Vector2.ONE * (size - 1) * 0.5
	var max_dist := center.length()

	for y in half:
		for x in half:
			var val := noise.get_noise_2d(x * scale, y * scale)
			val = (val + 1.0) / 2.0
			var normalized_dist := Vector2(x, y).distance_to(center) / max_dist
			val *= (1.0 - normalized_dist * 0.6)
			if val > threshold:
				positions.append(Vector2i(x, y))

	return positions

static func _reflect_quadrant(quadrant: Array[Vector2i], size: int) -> Array[Vector2i]:
	var seen := {}
	var result: Array[Vector2i] = []

	for pos in quadrant:
		# Four reflections: top-left, top-right, bottom-left, bottom-right
		var variants := [
			pos,
			Vector2i(size - 1 - pos.x, pos.y),
			Vector2i(pos.x, size - 1 - pos.y),
			Vector2i(size - 1 - pos.x, size - 1 - pos.y),
		]
		for v in variants:
			if not seen.has(v):
				seen[v] = true
				result.append(v)

	return result
