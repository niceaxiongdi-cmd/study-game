extends SceneTree
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Run = preload("res://scripts/core/run_manager.gd")
const Save = preload("res://scripts/storage/save_service.gd")
const Scene = preload("res://scenes/main.tscn")
var failures = 0
var checks = 0
var folder = "user://m2_test_" + str(Time.get_ticks_usec())

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", msg)
	return ok

func pack(run) -> Dictionary:
	return {"settings": {"schema": 1}, "profile": {"grade": run.profile.grade}, "learning_records": run.learning.data(), "run_checkpoint": run.checkpoint()}

func correct(run) -> void:
	run.submit(run.questions.instance_id, run.questions.attempt_id, Rules.test_value(run.questions.current), Rules.is_entry(run.questions.current))

func restore(save, run):
	var d = save.load_data()
	var next = Run.new()
	next.initialize()
	next.learning.restore(d.learning_records)
	if not check(next.restore_checkpoint(d.run_checkpoint), "Restore checkpoint"):
		return run
	check(next.state.phase == "paused", "Restored game is paused")
	check(next.resume_run(), "Resume")
	check(next.checkpoint() == run.checkpoint(), "Exact logical checkpoint: state, RNG, options, IDs, enemies, rewards")
	check(next.learning.data() == run.learning.data(), "Learning records restored exactly")
	return next

func _run() -> void:
	var save = Save.new(folder)
	var run = Run.new()
	check(run.initialize(), "Bank")
	check(run.learning.summary("empty").completed == 0, "Zero questions")
	check(run.start(1, 31, "en"), "Start")
	var q = run.questions.current.duplicate(true)
	var instance = run.questions.instance_id
	var attempt = run.questions.attempt_id
	var wrong = q.options.filter(func(o): return o.id != q.correct_option_id)[0].id
	check(run.submit(instance, attempt, wrong), "Wrong first")
	check(not run.submit(instance, attempt, wrong), "Duplicate wrong ignored")
	check(run.learning.progress[q.id].wrong == 1 and run.learning.pending(1,"en").has(q.id), "Wrong recorded once")
	check(run.learning.pending(1,"math").is_empty() and run.learning.pending(2,"en").is_empty(), "Grade/subject filtering")
	check(save.save(pack(run)), "Write wrong feedback")
	run = restore(save, run)
	check(run.retry(instance, attempt), "Retry after restore")
	check(save.save(pack(run)), "Second write rotates backup")
	run = restore(save, run)
	check(run.submit(instance, run.questions.attempt_id, q.correct_option_id), "Correct after retry")
	check(run.learning.summary(run.run_id).corrected == 1, "Corrected count")
	var stars = run.state.stars
	check(save.save(pack(run)), "Save settled feedback")
	run = restore(save, run)
	check(not run.submit(instance, run.questions.attempt_id, q.correct_option_id) and run.state.stars == stars, "No duplicate award after restore")
	run.continue_after(instance, run.questions.attempt_id)
	while run.state.phase == "quiz":
		correct(run)
		run.continue_after(run.questions.instance_id, run.questions.attempt_id)
	check(run.state.phase == "reward", "Reward phase")
	check(save.save(pack(run)), "Save reward")
	run = restore(save, run)
	var offer = run.rewards.offer_id
	var reward = run.rewards.offer[0]
	check(run.choose_reward(offer, reward), "Choose restored reward")
	check(not run.choose_reward(offer, reward), "No duplicate reward")
	run.rewards.hints_left = 1
	var hint_q = run.questions.current.id
	check(run.hint(run.questions.instance_id, run.questions.attempt_id), "Hint")
	check(save.save(pack(run)), "Save hint")
	run = restore(save, run)
	check(run.rewards.hints_left == 0 and run.questions.hinted and (Rules.is_entry(run.questions.current) or not run.questions.hidden_option_id.is_empty()), "Hint retained")
	correct(run)
	check(run.learning.progress[hint_q].hints == 1 and run.learning.summary(run.run_id).hinted == 1, "Hint recorded once")
	check(run.learning.progress[hint_q].independent == 0, "Hint not independent")
	check(run.learning.pending(1,"en",q.knowledge_id).has(q.id), "Knowledge filter")
	check(save.save(pack(run)), "Save learning")
	var backup = save.read("archive.bak")
	var handle = FileAccess.open(save.path("archive.json"), FileAccess.WRITE)
	handle.store_string("broken")
	handle.close()
	check(save.load_data() == backup and save.recovered, "Corrupt primary recovers verified backup")
	check(save.save(pack(run)), "Save after backup recovery")
	check(save.load_data() == pack(run), "Recovery saved")
	var stale = Save.new(folder)
	stale.load_data()
	var changed_data = pack(run)
	changed_data.profile.grade = 2
	check(save.save(changed_data), "Other instance advanced")
	check(not stale.save(pack(run)), "Stale instance cannot overwrite new data")
	check(save.load_data() == changed_data, "New revision intact")
	# Clear via explicit service call; no old backup left to resurrect data.
	check(save.save(save.empty(), true), "Clear")
	check(save.load_data() == save.empty() and not FileAccess.file_exists(save.path("archive.bak")), "No old learning or checkpoint after clear")
	var broken_dir = save.path("not_a_directory")
	handle = FileAccess.open(broken_dir, FileAccess.WRITE)
	handle.store_string("keep")
	handle.close()
	var broken = Save.new(broken_dir)
	check(not broken.save(pack(run)), "Write failure reported")
	check(FileAccess.get_file_as_string(broken_dir) == "keep", "Write failure non-destructive")
	var game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	game.handle_intent("pick_grade", [1])
	game.handle_intent("start", [1, "en"])
	var r = game.run
	var bad = r.questions.current.options.filter(func(o): return o.id != r.questions.current.correct_option_id)[0].id
	game.handle_intent("answer", [r.questions.instance_id, r.questions.attempt_id, bad])
	game.handle_intent("pause", [])
	check(r.state.phase == "paused", "Pause UI")
	var prior = game.archive()
	game.free()
	game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	check(game.run.state.phase == "grade_menu" and game.archive() == prior, "Fresh scene home retains exact paused state")
	game.handle_intent("continue_saved", [])
	check(game.run.state.phase == "feedback_wrong", "Resume wrong feedback")
	r = game.run
	var book_q = r.questions.current.duplicate(true)
	var score = r.state.stars
	r.state.phase = "subject_menu"
	game.handle_intent("book", [])
	game.handle_intent("book_subject", ["en"])
	check(r.state.phase == "book_question" and r.book_question.id == book_q.id, "Book loads missed question")
	game.handle_intent("book_answer", [book_q.correct_option_id])
	check(r.state.phase == "book_feedback" and r.state.stars == score and r.learning.pending(1,"en").is_empty(), "Book review no reward; pending removed")
	game.handle_intent("book_next", [])
	check(r.state.phase == "book_empty", "Book finished")
	check(game.store.load_data().learning_records == r.learning.data(), "Book persists")
	game.handle_intent("menu", [])
	game.handle_intent("pick_grade", [1])
	game.handle_intent("history", [])
	game.handle_intent("history_pick", ["en"])
	check(r.state.phase == "history" and r.snapshot().history.wrong == 1, "History subject UI")
	check(r.learning.totals(1, "math").wrong == 0, "History grade/subject isolated")
	game.handle_intent("menu", [])
	game.handle_intent("clear", [])
	check(r.state.phase == "clear_confirm", "Clear requires confirmation")
	game.handle_intent("cancel_clear", [])
	check(r.learning.progress.has(book_q.id), "Cancel retains records")
	game.handle_intent("clear", [])
	game.handle_intent("confirm_clear", [])
	check(r.learning.progress.is_empty() and game.store.load_data() == game.store.empty(), "Confirmed UI clear")
	game.store.blocked = true
	game.save_exit()
	check(game.exit_failed and game.panel.top.get_child(0).text == "不保存退出", "Write failure allows explicit exit without saving")
	var missed_run = Run.new()
	missed_run.initialize()
	missed_run.start(1, 5, "zh")
	var missed_q = missed_run.questions.current.duplicate(true)
	missed_run.learning.record(missed_run.run_id, missed_q, 1, 1, "answer", false)
	missed_run.state.phase = "end"
	missed_run.start(1, 999, "zh")
	check(missed_run.questions.current.id == missed_q.id, "Missed question prioritized in a new run")
	game.free()
	var bad_save = Save.new(folder + "_corrupt")
	check(bad_save.save(pack(run)) and bad_save.save(pack(run)), "Create isolated primary and backup")
	for name in ["archive.json", "archive.bak"]:
		handle = FileAccess.open(bad_save.path(name), FileAccess.WRITE)
		handle.store_string("bad")
		handle.close()
	check(bad_save.load_data() == bad_save.empty() and bad_save.blocked, "Both damaged: safe empty view, writes blocked")
	check(not bad_save.save(pack(run)) and FileAccess.get_file_as_string(bad_save.path("archive.json")) == "bad", "Corrupt archive not overwritten")
	check(bad_save.save(bad_save.empty(), true), "Explicit clear can recover")
	handle = FileAccess.open(bad_save.path("archive.json"), FileAccess.WRITE)
	handle.store_string(JSON.stringify({"version": 99}))
	handle.close()
	bad_save.load_data()
	check(bad_save.blocked and not bad_save.save(pack(run)), "Future schema not overwritten")
	print("M2 CHECKS ", checks, " FAILURES ", failures)
	quit(0 if failures == 0 else 1)
