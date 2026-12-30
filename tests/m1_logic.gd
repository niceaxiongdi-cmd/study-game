extends SceneTree
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Run = preload("res://scripts/core/run_manager.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
const State = preload("res://scripts/core/run_state.gd")

var failures = 0
var hint_tested = false

func _initialize() -> void:
	call_deferred("_run")

func check(result: bool, description: String) -> void:
	if not result:
		failures += 1
		printerr("FAIL: ", description)

func _run() -> void:
	var repo = Repo.new()
	check(repo.load_bank(false), "Validate official-only repository")
	check(repo.query("en", 1).is_empty(), "Draft items excluded by default")
	check(repo.load_bank(true), "Draft repository validation: " + str(repo.errors))
	check(repo.query("en", 0).is_empty() and repo.query("x", 1).is_empty(), "No wrong grade or subject fallback")
	for grade in range(1, 7):
		for subject in Repo.SUBJECTS:
			var pool = repo.query(subject, grade)
			check(pool.size() == 23, "Pool size for " + subject + str(grade))
			for q in pool:
				check(q["grade"] == grade and q["subject"] == subject, "Correct grade/subject")
	var state = State.new()
	check(not state.transition("quiz"), "Invalid transition rejected")
	check(state.transition("room_enter") and state.transition("quiz"), "Valid transitions")
	check(state.suspend() and state.phase == "paused" and state.resume() and state.phase == "quiz", "Pause/resume phase")
	for grade in range(1, 7):
		for subject in Repo.SUBJECTS:
			var trace1 = run_grade(grade, 783 + grade, subject)
			var trace2 = run_grade(grade, 783 + grade, subject)
			check(trace1 == trace2 and trace1.size() >= 11, "Deterministic run grade " + str(grade) + subject)
	check(hint_tested, "At least one hint exercised")
	print("M1 LOGIC CHECKS: ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	quit(0 if failures == 0 else 1)

func run_grade(grade: int, test_seed: int, subject: String) -> Array:
	var run = Run.new()
	check(run.initialize(), "Initialize")
	check(not run.start(0), "Invalid grade rejected")
	if not run.start(grade, test_seed, subject):
		check(false, "Start")
		return []
	var trace = []
	var unique = {}
	var boss_subjects = {}
	var offers = 0
	var made_error = false
	while run.state.phase == "quiz" and trace.size() < 16:
		var q = run.questions.current
		var typed = Rules.is_entry(q)
		var correct = Rules.test_value(q)
		var instance = run.questions.instance_id
		var attempt = run.questions.attempt_id
		var before = run.state.completed
		var stars = run.state.stars
		var progress = run.battle.progress
		check(not unique.has(q["id"]) and q["grade"] == grade and q["subject"] == subject, "Unique same-grade/subject question")
		unique[q["id"]] = true
		if run.state.room == 5:
			boss_subjects[q["subject"]] = true
		trace.append([q["id"], q["options"].map(func(o): return o["id"]), run.state.room])
		check(not run.submit(instance - 1, attempt, correct, typed), "Stale instance")
		check(not run.submit(instance, attempt, "" if typed else "missing", typed), "Invalid option")
		if not made_error:
			var wrong = Rules.test_value(q, false)
			check(run.submit(instance, attempt, wrong, typed), "Wrong option accepted")
			check(run.state.phase == "feedback_wrong" and run.state.completed == before and run.battle.progress == progress and run.state.stars == stars, "Wrong has no game penalty")
			check(not run.continue_after(instance, attempt), "Wrong cannot continue")
			check(run.retry(instance, attempt), "Retry same question")
			check(not run.submit(instance, attempt, correct, typed), "Old attempt refused")
			attempt = run.questions.attempt_id
			made_error = true
		if run.rewards.hints_left > 0:
			var remaining = run.rewards.hints_left
			check(run.hint(instance, attempt), "Hint used")
			check((typed or run.questions.hidden_option_id != q["correct_option_id"]) and run.rewards.hints_left == remaining - 1, "Hint excludes wrong only")
			check(not run.hint(instance, run.questions.attempt_id), "Duplicate hint refused")
			attempt = run.questions.attempt_id
			check(not run.submit(instance, attempt, run.questions.hidden_option_id, typed), "Hidden option refused")
			hint_tested = true
		if not run.submit(instance, attempt, correct, typed):
			check(false, "Correct answer accepted")
			return trace
		check(run.state.completed == before + 1 and run.battle.progress == progress + 1, "Single logical attack")
		check(not run.submit(instance, attempt, correct, typed), "Duplicate answer")
		check(run.continue_after(instance, attempt), "Continue")
		check(not run.continue_after(instance, attempt), "Duplicate continuation")
		if run.state.phase == "reward":
			check(run.rewards.offer.size() == 3 and run.rewards.offer[0] != run.rewards.offer[1] and run.rewards.offer[1] != run.rewards.offer[2] and run.rewards.offer[0] != run.rewards.offer[2], "Three different rewards")
			var choice = "hint_scroll" if run.rewards.offer.has("hint_scroll") else run.rewards.offer[0]
			var offer_id = run.rewards.offer_id
			check(not run.choose_reward(offer_id - 1, choice), "Stale reward offer")
			check(not run.choose_reward(offer_id, "missing"), "Unoffered reward")
			if not run.choose_reward(offer_id, choice):
				check(false, "Choose reward")
				return trace
			check(not run.choose_reward(offer_id, choice), "Duplicate reward")
			offers += 1
	check(run.state.phase == "end" and run.state.completed >= 11 and run.state.completed <= 15, "Whole run")
	check(offers == 4 and boss_subjects.size() == 1 and boss_subjects.has(subject), "Rooms/Boss schedule")
	check(run.state.errors.size() == 1 and run.state.first_try_correct == run.state.completed - 1, "Summary")
	var completed = run.state.completed
	check(run.review() and run.next_review(0) and run.state.phase == "end" and run.state.completed == completed, "Review changes no score")
	trace.append([completed, run.state.stars, run.state.upgrades.duplicate()])
	# Tokens survive new runs, so a prior run callback cannot act on a new question.
	var old_instance = run.questions.instance_id
	var old_attempt = run.questions.attempt_id
	check(run.start(grade, test_seed, subject), "New run")
	check(not run.submit(old_instance, old_attempt, "a"), "Old run answer rejected")
	return trace
