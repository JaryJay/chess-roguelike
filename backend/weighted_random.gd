class_name WeightedRandom

static func pick_index(weights: Array[float]) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	var value := randf() * total
	for i in weights.size():
		if value < weights[i]:
			return i
		value -= weights[i]
	return weights.size() - 1
