extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const State = preload("res://scripts/core/run_state.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
const Questions = preload("res://scripts/learning/question_engine.gd")
const Battle = preload("res://scripts/battle/battle_state.gd")
const Rewards = preload("res://scripts/roguelite/reward_service.gd")
const Random = preload("res://scripts/core/run_random.gd")
const Learning = preload("res://scripts/learning/learning_service.gd")
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Difficulty = preload("res://scripts/learning/difficulty_policy.gd")
const TOTAL_ROOMS = 5
var learning = Learning.new()
var run_id = ""
var subject = "math"
var book_subject = ""
var history_subject = ""
var configuring_subject = ""
var book_knowledge = ""
var book_ids: Array = []
var book_question: Dictionary = {}
var book_correct = false
var book_index = 0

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

func pick_grade(grade: int) -> bool:
	if state.phase != "grade_menu" or not profile.choose_default(grade):
		return false
	state.phase = "subject_menu"
	changed.emit()
	return true

func start(grade: int, fixed_seed: int = -1, selected_subject: String = "math") -> bool:
	if not state.phase in ["grade_menu", "subject_menu", "end"] or not profile.select(grade) or not selected_subject in Repository.SUBJECTS:
		return false
	if repository.query(selected_subject, grade).filter(func(q): return q.difficulty == "basic").size() < 15:
		error_message = "这一科的题目还不够，请选其他科目。"
		state.phase = "error"
		changed.emit()
		return false
	if state.phase == "grade_menu":
		profile.default_grade = grade
	subject = selected_subject
	run_id = Crypto.new().generate_random_bytes(16).hex_encode()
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
	subjects = [subject]
	enter_room()
	return true

func enter_room() -> void:
	rewards.start_room(state.upgrades)
	battle.setup(state.room, TOTAL_ROOMS, rng)
	room_started.emit(battle.enemies.duplicate(true), attack_color)
	open_question()

func open_question() -> void:
	var level = Difficulty.target(learning, profile.grade, subject, profile.adaptive)
	var eligible = Difficulty.eligible(repository.query(subject, profile.grade), questions.used_ids, level)
	var pool = []
	# One review at a room's entrance, then another variant if available. Other slots use regular practice.
	if battle.progress == 0:
		var missed = learning.due(profile.grade, subject, run_id)
		pool = eligible.filter(func(q): return missed.has(q.id))
		if pool.is_empty() and profile.grade <= 2 and state.room in [1, 3]:
			pool = eligible.filter(func(q): return q.type == "image_choice")
		if pool.is_empty() and state.room in [2, 4]:
			pool = eligible.filter(func(q): return Rules.is_entry(q))
	elif battle.progress == 1 and not questions.current.is_empty() and learning.was_revisit(run_id, questions.instance_id):
		pool = eligible.filter(func(q): return q.knowledge_id == questions.current.knowledge_id)
	if pool.is_empty():
		pool = Difficulty.prefer(eligible, level)
	if not questions.start(pool, rng):
		error_message = "%s · %s 暂无符合要求的题目，不会切换到其他年级。" % [Profile.NAMES[profile.grade - 1], Repository.LABELS[subject]]
		state.transition("error")
	else:
		state.transition("quiz")
	changed.emit()

func submit(instance: int, attempt: int, option: String, typed: bool = false) -> bool:
	if state.phase != "quiz":
		return false
	var result = questions.submit_text(instance, attempt, option) if typed else questions.submit(instance, attempt, option)
	if result.is_empty():
		return false
	feedback = result
	learning.record(run_id, questions.current, instance, attempt, "answer", result["correct"], result["independent"])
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
	learning.record(run_id, questions.current, instance, attempt, "hint")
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

func menu(park_paused: bool = false) -> bool:
	if not (park_paused and state.phase == "paused") and not state.phase in ["subject_menu", "end", "error", "book_subject", "book_empty", "book_question", "book_feedback", "clear_confirm", "history_subject", "history"]:
		return false
	state.phase = "grade_menu"
	profile.select(profile.default_grade)
	state.reset_progress()
	state.suspended_phase = ""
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
		"subject": subject, "summary": learning.summary(run_id),
		"default_grade": profile.default_grade, "subject_grades": profile.overrides.duplicate(), "configuring_subject": configuring_subject, "adaptive": profile.adaptive, "sound_enabled": profile.sound_enabled, "reduced_motion": profile.reduced_motion,
		"history_subject": history_subject, "history": learning.totals(profile.effective_grade(history_subject), history_subject),
		"book_subject": book_subject, "book_knowledge": book_knowledge, "book_question": book_question.duplicate(true),
		"book_total": book_ids.size(), "book_index": book_index, "book_correct": book_correct,
		"completed": state.completed, "stars": state.stars, "first_try": state.first_try_correct,
		"independent": state.independent_correct, "mistake_count": state.errors.size(),
		"question": questions.current.duplicate(true), "instance": questions.instance_id,
		"attempt": questions.attempt_id, "hidden": questions.hidden_option_id,
		"hints": rewards.hints_left, "hinted": questions.hinted, "offer": rewards.offer.duplicate(), "offer_id": rewards.offer_id,
		"review_question": review_question.duplicate(true), "review_index": state.review_index,
		"error": error_message, "run_seed": run_seed
	}

# Pause and save operate only on stable logical states, never animation frames.
func pause_run() -> bool:
	if not state.suspend():
		return false
	changed.emit()
	return true

func resume_run() -> bool:
	if not state.resume():
		return false
	changed.emit()
	return true

const STATE_FIELDS = ["phase", "room", "completed", "first_try_correct", "independent_correct", "stars", "errors", "upgrades", "review_index", "suspended_phase"]
const QUESTION_FIELDS = ["current", "used_ids", "wrong", "hinted", "hidden_option_id", "locked", "instance_id", "attempt_id"]
const BATTLE_FIELDS = ["enemies", "progress"]
const REWARD_FIELDS = ["offer", "offer_id", "consumed", "hints_left"]
func fields(obj, keys: Array) -> Dictionary:
	var d = {}
	for key in keys:
		var value = obj.get(key)
		d[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return d

func apply_fields(obj, keys: Array, d: Dictionary) -> bool:
	for key in keys:
		if not d.has(key) or typeof(d[key]) != typeof(obj.get(key)):
			return false
	for key in keys:
		obj.set(key, d[key])
	return true

func checkpoint() -> Dictionary:
	if not state.phase in ["quiz", "feedback_correct", "feedback_wrong", "reward", "paused"]:
		return {}
	return {"version": 1, "run_id": run_id, "subject": subject, "grade": profile.grade, "seed": run_seed, "rng_state": rng.state, "state": fields(state, STATE_FIELDS), "questions": fields(questions, QUESTION_FIELDS), "battle": fields(battle, BATTLE_FIELDS), "rewards": fields(rewards, REWARD_FIELDS), "feedback": feedback.duplicate(true), "color": attack_color}

func restore_checkpoint(d: Dictionary) -> bool:
	if d.get("version") != 1 or not d.get("run_id") is String or d.run_id.is_empty() or not d.get("subject") in Repository.SUBJECTS or not d.get("grade") is int or not d.get("seed") is int or not d.get("rng_state") is int:
		return false
	for key in ["state", "questions", "battle", "rewards", "feedback"]:
		if not d.get(key) is Dictionary:
			return false
	var st: Dictionary = d.state
	var phase = st.get("suspended_phase") if st.get("phase") == "paused" else st.get("phase")
	if not phase in ["quiz", "feedback_correct", "feedback_wrong", "reward"] or not st.get("room") is int or st.room < 1 or st.room > 5:
		return false
	var q = d.questions.get("current")
	if not q is Dictionary or not repository.validate(q, d.subject, d.grade):
		return false
	var pool = repository.query(d.subject, d.grade)
	if not pool.any(func(item): return item.id == q.id):
		return false
	if not profile.select(d.grade):
		return false
	if not apply_fields(state, STATE_FIELDS, d.state) or not apply_fields(questions, QUESTION_FIELDS, d.questions) or not apply_fields(battle, BATTLE_FIELDS, d.battle) or not apply_fields(rewards, REWARD_FIELDS, d.rewards):
		state = State.new()
		questions = Questions.new()
		battle = Battle.new()
		rewards = Rewards.new()
		return false
	run_id = d.run_id
	subject = d.subject
	subjects = [subject]
	run_seed = d.seed
	rng.seed = run_seed
	rng.state = d.rng_state
	feedback = d.feedback
	attack_color = d.get("color", Color("#ffda88"))
	state.phase = "paused"
	state.suspended_phase = phase
	room_started.emit(battle.enemies.duplicate(true), attack_color)
	return true

func open_book() -> void:
	if state.phase == "subject_menu":
		state.phase = "book_subject"
		changed.emit()

func choose_book(selected: String, knowledge: String = "") -> void:
	if not state.phase in ["book_subject", "book_empty", "book_question", "book_feedback"] or not selected in Repository.SUBJECTS:
		return
	book_subject = selected
	book_knowledge = knowledge
	book_ids = learning.pending(profile.effective_grade(selected), selected, knowledge)
	book_index = 0
	load_book_question()

func load_book_question() -> void:
	book_question = {}
	while book_index < book_ids.size():
		var id = book_ids[book_index]
		for q in repository.query(book_subject, profile.effective_grade(book_subject)):
			if q.id == id:
				book_question = q
				book_question.options = Random.shuffle(q.options, rng)
				state.phase = "book_question"
				changed.emit()
				return
		book_index += 1
	state.phase = "book_empty"
	changed.emit()

func book_answer(id: String, typed: bool = false) -> void:
	if state.phase != "book_question":
		return
	if typed:
		if not Rules.valid_entry(book_question, id):
			return
		book_correct = Rules.matches(book_question, id)
	else:
		if Rules.is_entry(book_question) or not book_question.options.any(func(o): return o.id == id):
			return
		book_correct = id == book_question.correct_option_id
	learning.review(book_question, book_correct)
	state.phase = "book_feedback"
	changed.emit()

func book_next() -> void:
	if state.phase != "book_feedback":
		return
	if book_correct:
		book_index += 1
	load_book_question()

func book_filter() -> void:
	if not state.phase in ["book_empty", "book_question", "book_feedback"]:
		return
	var ids: Array = learning.pending(profile.effective_grade(book_subject), book_subject)
	var keys: Array = [""]
	for id in ids:
		var key = learning.progress[id].knowledge_id
		if not keys.has(key):
			keys.append(key)
	var next = keys[(keys.find(book_knowledge) + 1) % keys.size()]
	choose_book(book_subject, next)

func open_history() -> void:
	if state.phase == "subject_menu":
		state.phase = "history_subject"
		changed.emit()

func choose_history(selected: String) -> void:
	if state.phase == "history_subject" and selected in Repository.SUBJECTS:
		history_subject = selected
		state.phase = "history"
		changed.emit()

func open_settings() -> void:
	if state.phase == "subject_menu":
		state.phase = "subject_settings"
		changed.emit()

func config_subject(selected: String) -> void:
	if state.phase == "subject_settings" and selected in Repository.SUBJECTS:
		configuring_subject = selected
		state.phase = "subject_grade"
		changed.emit()

func set_subject_grade(value: int) -> void:
	if state.phase == "subject_grade" and profile.set_subject(configuring_subject, value):
		state.phase = "subject_settings"
		changed.emit()

func settings_back() -> void:
	if state.phase == "subject_grade":
		state.phase = "subject_settings"
	elif state.phase == "subject_settings":
		state.phase = "subject_menu"
	else:
		return
	changed.emit()

func toggle_adaptive() -> void:
	if state.phase == "subject_settings":
		profile.adaptive = not profile.adaptive
		changed.emit()
