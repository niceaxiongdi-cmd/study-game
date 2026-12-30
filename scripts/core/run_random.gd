extends RefCounted

static func shuffle(values: Array, rng: RandomNumberGenerator) -> Array:
	var result = values.duplicate(true)
	for i in range(result.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var old = result[i]
		result[i] = result[j]
		result[j] = old
	return result
