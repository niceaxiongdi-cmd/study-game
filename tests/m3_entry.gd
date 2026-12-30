extends SceneTree
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
const Scene = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/storage/save_service.gd")
var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, desc: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", desc)
	return ok

func find_field(node: Node):
	if node is LineEdit:
		return node
	for child in node.get_children():
		var found = find_field(child)
		if found != null:
			return found
	return null

func find_button(node: Node, label: String):
	if node is Button and node.text == label:
		return node
	for child in node.get_children():
		var found = find_button(child, label)
		if found != null:
			return found
	return null

func fill(field: LineEdit, value: String) -> void:
	field.text = value
	field.text_changed.emit(value)

func _run() -> void:
	var repo = Repo.new()
	check(repo.load_bank(true), "Draft bank")
	var total = 0
	for grade in range(1,7):
		for subject in Repo.SUBJECTS:
			var entries = repo.query(subject,grade).filter(func(q): return Rules.is_entry(q))
			check(entries.size() == 3, "Three typed questions per pool")
			for q in entries:
				total += 1
				check(Rules.matches(q, Rules.solution(q)), "Canonical answer accepted")
				check(not Rules.matches(q, Rules.test_value(q,false)), "Wrong answer rejected")
	check(total == 54, "54 new questions")
	var math = repo.query("math",1)[20]
	var zh = repo.query("zh",1)[20]
	var en = repo.query("en",1)[20]
	check(Rules.matches(math,"２６") and Rules.matches(math,"026.00") and not Rules.matches(math,"25.999"), "Numeric normalization exact")
	check(not Rules.valid_entry(math,"10+16") and not Rules.valid_entry(math,"2.6e1") and not Rules.valid_entry(math,"  "), "No expression evaluation or empty input")
	check(Rules.matches(en," ＡＰＰＬＥ ") and Rules.matches(en,"Apple") and not Rules.matches(en,"aple"), "English case and width, spelling exact")
	check(Rules.matches(zh,"隻") and Rules.matches(zh,"只") and not Rules.matches(zh,"条"), "Explicit Chinese variants")
	var bad = en.duplicate(true)
	bad.accepted_answers = []
	check(not repo.validate(bad,"en",1), "Entry needs answer list")
	bad = en.duplicate(true)
	bad.options = [{"id":"a","text":"apple"}]
	check(not repo.validate(bad,"en",1), "Entry cannot expose answer choices")
	var game = Scene.instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	await process_frame
	for q in [zh,math,en]:
		var r = game.run
		r.state.phase = "grade_menu"
		r.start(1, 17, q.subject)
		# Isolate the exact example inside a normal battle state.
		check(r.questions.start([q],r.rng), "Force example fixture")
		game.refresh()
		var field = find_field(game.panel.content)
		var submit = find_button(game.panel.content,"提交答案")
		if not check(field is LineEdit and submit is Button and submit.disabled, "True empty input and disabled submit"):
			continue
		var current_instance = r.questions.instance_id
		var current_attempt = r.questions.attempt_id
		submit.pressed.emit()
		check(r.state.phase == "quiz" and r.state.completed == 0, "Empty not an attempt")
		check(not r.submit(current_instance,current_attempt,"a"), "Choice ID cannot settle entry")
		var wrong = Rules.test_value(q,false)
		fill(field,wrong)
		check(not submit.disabled, "Nonempty valid entry enabled")
		submit.pressed.emit()
		check(r.state.phase == "feedback_wrong" and r.state.stars == 0 and r.state.completed == 0, "Wrong no penalty")
		find_button(game.panel.content,"再试一次").pressed.emit()
		check(r.state.phase == "quiz" and r.questions.current.id == q.id, "Retry same entry")
		r.rewards.hints_left = 1
		game.refresh()
		find_button(game.panel.content,"给我一点提示").pressed.emit()
		check(r.questions.hinted and r.rewards.hints_left == 0 and r.questions.hidden_option_id == "", "Entry clue dispensed once")
		check(not r.hint(r.questions.instance_id,r.questions.attempt_id), "Duplicate hint rejected")
		field = find_field(game.panel.content)
		submit = find_button(game.panel.content,"提交答案")
		fill(field,Rules.solution(q))
		if q.subject == "math":
			field.text_submitted.emit(field.text)
		else:
			submit.pressed.emit()
		submit.pressed.emit()
		check(r.state.phase == "feedback_correct" and r.state.completed == 1 and r.battle.progress == 1, "Single attack and completion")
		check(r.learning.summary(r.run_id).hinted == 1 and r.learning.summary(r.run_id).corrected == 1 and r.learning.summary(r.run_id).independent == 0, "Entry hint/wrong stats")
		check(not str(r.learning.data()).contains(wrong), "No typed raw answer stored in learning events")
		# Saved body stores the question and logical result, not the student's text.
		var save = Save.new("user://entry_test_" + str(Time.get_ticks_usec()))
		var archive = game.archive()
		check(save.save(archive), "Persist entry checkpoint")
		var resumed = game.run.get_script().new()
		resumed.initialize()
		var data = save.load_data()
		resumed.learning.restore(data.learning_records)
		check(resumed.restore_checkpoint(data.run_checkpoint) and resumed.resume_run(), "Restore typed feedback")
		check(resumed.checkpoint() == r.checkpoint(), "Typed checkpoint exact")
		check(not resumed.submit(resumed.questions.instance_id,resumed.questions.attempt_id,Rules.solution(q),true), "Settled typed checkpoint cannot award twice")
		# Same exercise is usable in the mistake book with no reward.
		r.state.phase = "subject_menu"
		r.open_book()
		r.choose_book(q.subject)
		check(r.state.phase == "book_question" and r.book_question.id == q.id, "Typed mistake book")
		field = find_field(game.panel.content)
		submit = find_button(game.panel.content,"提交答案")
		fill(field,Rules.solution(q))
		var score = r.state.stars
		submit.pressed.emit()
		check(r.state.phase == "book_feedback" and r.book_correct and r.state.stars == score and r.learning.pending(1,q.subject).is_empty(), "Correct book entry without game rewards")
		await process_frame
	game.free()
	print("ENTRY CHECKS ",checks," FAILURES ",failures)
	quit(1 if failures else 0)
