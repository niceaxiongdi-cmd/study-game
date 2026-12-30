extends RefCounted
const TIERS = ["basic", "intermediate", "challenge"]

# A fixed threshold over recent completed question instances in the same pool.
# Hints, corrections and errors never count as independent mastery.
static func target(learning, grade: int, subject: String, enabled: bool) -> int:
	if not enabled:
		return 0
	var history = []
	for rec in learning.records.values():
		if rec.grade == grade and rec.subject == subject and rec.completed:
			history.append(bool(rec.independent))
	if history.size() < 4 or not history[-1] or not history[-2]:
		return 0
	var recent = history.slice(maxi(0, history.size() - 6))
	var n = recent.count(true)
	if recent.size() == 6 and n >= 5:
		return 2
	if n >= 3 and float(n) / recent.size() >= 0.75:
		return 1
	return 0

static func eligible(pool: Array, used: Array, level: int) -> Array:
	return pool.filter(func(q): return not used.has(q.id) and TIERS.find(q.difficulty) in range(level + 1))

static func prefer(pool: Array, level: int) -> Array:
	for tier in range(level, -1, -1):
		var candidates = pool.filter(func(q): return q.difficulty == TIERS[tier])
		if not candidates.is_empty():
			return candidates
	return []
