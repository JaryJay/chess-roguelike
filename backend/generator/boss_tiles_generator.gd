class_name BossTilesGenerator

static func generate_boss_board(retries: int = 10) -> Board:
	var size := Config.boss_max_board_size
	var half := size / 2
	var min_tiles := 40

	for _retry in retries:
		var quadrant := _generate_quadrant(half)
		var full := _reflect_quadrant(quadrant, size)
		var pruned := TilesGenerator.prune_positions(full)
		var normalized := TilesGenerator.normalize_positions(pruned)

		if normalized.size() >= min_tiles:
			var board := Board.new()
			board.tile_map.set_tiles(normalized)
			return board

		print("BossTilesGenerator: only %d tiles, retrying" % normalized.size())

	push_error("BossTilesGenerator: failed after %d retries" % retries)
	return Board.new()

static func _generate_quadrant(half: int) -> Array[Vector2i]:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.offset = Vector3(0.5, 0.5, 0.5)

	var positions: Array[Vector2i] = []
	var scale := Config.tile_generation_noise_scale
	var threshold := Config.tile_generation_threshold

	for y in half:
		for x in half:
			var val := noise.get_noise_2d(x * scale, y * scale)
			val = (val + 1.0) / 2.0
			# Bias toward the outer edge of the quadrant (away from center of full board)
			var dist := Vector2(x, y).distance_to(Vector2(half, half))
			var normalized_dist := dist / (half * sqrt(2.0))
			val = val * (1.0 + normalized_dist * 0.4)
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
