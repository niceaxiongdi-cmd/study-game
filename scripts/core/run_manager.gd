extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const State = preload("res://scripts/core/run_state.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
const Questions = preload("res://scripts/learning/question_engine.gd")
const Battle = preload("res://scripts/battle/battle_state.gd")
const Rewards = preload("res://scripts/roguelite/reward_service.gd")
const Random = preload("res://scripts/core/run_random.gd")
const TOTAL_ROOMS = 5

signal changed
signal room_started(enemies: Array, color: Color)
signal attack_performed(hit: Dictionary, color: Color)

var profile = Profile.new()
var state = State.new()
var repository = Repository.new()
var questions = Questions.new()
var battle = Battle.new()
var rewards = Rewards.new()
var rng = RandomNumberGenerator.new()
var subjects: Array = []
var run_seed: int = 0
var feedback: Dictionary = {}
var attack_color = Color("#ffda88")
var error_message = ""

func initialize(allow_draft: bool = true) -> bool:
	if not repository.load_bank(allow_draft):
		error_message = "题库文件校验失败，请检查资源。"
		state.transition("error")
		return false
	return true

func start(grade: int, fixed_seed: int = -1) -> bool:
	if not state.phase in ["grade_menu", "end"] or not profile.select(grade):
		return false
	if not state.transition("room_enter"):
		return false
	if fixed_seed == -1:
		rng.randomize()
		run_seed = rng.seed
	else:
		run_seed = fixed_seed
		rng.seed = fixed_seed
	state.reset_progress()
	questions.reset()
	feedback.clear()
	attack_color = Color("#ffda88")
	subjects = Random.shuffle(Repository.SUBJECTS, rng)
	enter_room()
	return true

func enter_room() -> void:
	rewards.start_room(state.upgrades)
	battle.setup(state.room, TOTAL_ROOMS, rng)
	room_started.emit(battle.enemies.duplicate(true), attack_color)
	open_question()

func open_question() -> void:
	var subject: String = subjects[battle.progress] if state.room == TOTAL_ROOMS else subjects[(state.room - 1) % subjects.size()]
	if not questions.start(repository.query(subject, profile.effective_grade(subject)), rng):
		error_message = "%s · %s 暂无符合要求的题目，不会切换到其他年级。" % [Profile.NAMES[profile.grade - 1], Repository.LABELS[subject]]
		state.transition("error")
	else:
		state.transition("quiz")
	changed.emit()

func submit(instance: int, attempt: int, option: String) -> bool:
	if state.phase != "quiz":
		return false
	var result = questions.submit(instance, attempt, option)
	if result.is_empty():
		return false
	feedback = result
	if result["correct"]:
		if not state.transition("feedback_correct"):
			return false
		var hit = battle.attack()
		state.completed += 1
		state.first_try_correct += int(result["first_try"])
		state.independent_correct += int(result["independent"])
		state.stars += rewards.stars_for_answer(state.upgrades, state.completed, result["first_try"], battle.cleared())
		attack_performed.emit(hit, attack_color)
	else:
		state.transition("feedback_wrong")
		if result["first_wrong"]:
			state.errors.append(questions.current.duplicate(true))
	changed.emit()
	return true

func retry(instance: int, attempt: int) -> bool:
	if state.phase != "feedback_wrong" or not questions.retry(instance, attempt, rng):
		return false
	state.transition("quiz")
	changed.emit()
	return true

func hint(instance: int, attempt: int) -> bool:
	if state.phase != "quiz" or rewards.hints_left <= 0 or not questions.hint(instance, attempt, rng):
		return false
	rewards.hints_left -= 1
	changed.emit()
	return true

func continue_after(instance: int, attempt: int) -> bool:
	if state.phase != "feedback_correct" or not questions.token_matches(instance, attempt):
		return false
	if not battle.cleared():
		open_question()
	elif state.room == TOTAL_ROOMS:
		state.transition("end")
		changed.emit()
	else:
		rewards.create_offer(rng)
		state.transition("reward")
		changed.emit()
	return true

func choose_reward(offer_id: int, id: String) -> bool:
	if state.phase != "reward" or not rewards.choose(offer_id, id, state.upgrades):
		return false
	attack_color = Color(Rewards.COLORS[id])
	state.room += 1
	state.transition("room_enter")
	enter_room()
	return true

func menu() -> bool:
	if not state.transition("grade_menu"):
		return false
	state.reset_progress()
	state.room = 0
	battle.enemies.clear()
	questions.reset()
	room_started.emit([], attack_color)
	changed.emit()
	return true

func review() -> bool:
	if state.errors.is_empty() or not state.transition("review"):
		return false
	state.review_index = 0
	changed.emit()
	return true

func next_review(index: int) -> bool:
	if state.phase != "review" or index != state.review_index:
		return false
	state.review_index += 1
	if state.review_index >= state.errors.size():
		state.transition("end")
	changed.emit()
	return true

func snapshot() -> Dictionary:
	var review_question = state.errors[state.review_index] if state.phase == "review" else {}
	return {
		"phase": state.phase, "grade": profile.grade, "room": state.room,
		"completed": state.completed, "stars": state.stars, "first_try": state.first_try_correct,
		"independent": state.independent_correct, "mistake_count": state.errors.size(),
		"question": questions.current.duplicate(true), "instance": questions.instance_id,
		"attempt": questions.attempt_id, "hidden": questions.hidden_option_id,
		"hints": rewards.hints_left, "offer": rewards.offer.duplicate(), "offer_id": rewards.offer_id,
		"review_question": review_question.duplicate(true), "review_index": state.review_index,
		"error": error_message, "run_seed": run_seed
	}
