extends RefCounted
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Random = preload("res://scripts/core/run_random.gd")

var current: Dictionary = {}
var used_ids: Array = []
var wrong = false
var hinted = false
var hidden_option_id = ""
var locked = false
var instance_id = 0
var attempt_id = 0

func reset() -> void:
	current.clear()
	used_ids.clear()
	locked = true

func start(pool: Array, rng: RandomNumberGenerator) -> bool:
	if pool.is_empty():
		return false
	var unused = pool.filter(func(q): return not used_ids.has(q["id"]))
	if unused.is_empty():
		return false
	current = unused[rng.randi_range(0, unused.size() - 1)].duplicate(true)
	used_ids.append(current["id"])
	instance_id += 1
	wrong = false
	hinted = false
	hidden_option_id = ""
	new_attempt(rng)
	return true

func new_attempt(rng: RandomNumberGenerator) -> void:
	attempt_id += 1
	locked = false
	current["options"] = Random.shuffle(current["options"], rng)

func token_matches(instance: int, attempt: int) -> bool:
	return instance == instance_id and attempt == attempt_id and not current.is_empty()

func submit(instance: int, attempt: int, option_id: String) -> Dictionary:
	if Rules.is_entry(current) or not token_matches(instance, attempt) or locked or option_id == hidden_option_id:
		return {}
	if not current["options"].any(func(o): return o["id"] == option_id):
		return {}
	return settle(option_id == current["correct_option_id"])

func submit_text(instance: int, attempt: int, raw: String) -> Dictionary:
	if not token_matches(instance, attempt) or locked or not Rules.valid_entry(current, raw):
		return {}
	return settle(Rules.matches(current, raw))

func settle(correct: bool) -> Dictionary:
	locked = true
	var first_wrong = not correct and not wrong
	if not correct:
		wrong = true
	return {"correct": correct, "first_wrong": first_wrong, "first_try": not wrong, "independent": not wrong and not hinted}

func retry(instance: int, attempt: int, rng: RandomNumberGenerator) -> bool:
	if not token_matches(instance, attempt) or not locked or not wrong:
		return false
	new_attempt(rng)
	return true

func hint(instance: int, attempt: int, rng: RandomNumberGenerator) -> bool:
	if not token_matches(instance, attempt) or locked or hinted:
		return false
	if Rules.is_entry(current):
		hinted = true
		new_attempt(rng)
		return true
	var wrong_options = current["options"].filter(func(o): return o["id"] != current["correct_option_id"])
	if wrong_options.is_empty():
		return false
	hidden_option_id = wrong_options[rng.randi_range(0, wrong_options.size() - 1)]["id"]
	hinted = true
	new_attempt(rng)
	return true
