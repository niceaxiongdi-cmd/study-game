extends SceneTree
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Run = preload("res://scripts/core/run_manager.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
const Learning = preload("res://scripts/learning/learning_service.gd")
const Policy = preload("res://scripts/learning/difficulty_policy.gd")
const Scene = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/storage/save_service.gd")
var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func buttons(n: Node) -> Array:
	var result = []
	if n is Button:
		result.append(n)
	for child in n.get_children():
		result.append_array(buttons(child))
	return result

func find_field(n: Node):
	if n is LineEdit:
		return n
	for c in n.get_children():
		var found = find_field(c)
		if found != null:
			return found
	return null

func click(game, text: String) -> bool:
	for b in buttons(game.panel.content):
		if b.text == text:
			b.pressed.emit()
			return true
	return false

func _run() -> void:
	var r = Run.new()
	check(r.initialize(), "Load draft")
	for grade in range(1, 7):
		for subject in Repo.SUBJECTS:
			var p = r.repository.query(subject, grade)
			check(p.size() == 23 and p.filter(func(q): return q.difficulty == "basic").size() >= 15, "Pool capacity")
			check(p.any(func(q): return q.difficulty == "intermediate") and p.any(func(q): return q.difficulty == "challenge"), "All tiers")
			if grade <= 2:
				check(p.filter(func(q): return q.type == "image_choice").size() >= 2, "Low grade visual items")
				if subject == "en":
					check(p.all(func(q): return q.type_label in Repo.VOCAB_TYPES), "Vocabulary only")
	var repo = Repo.new()
	check(repo.load_bank(false) and repo.query("en", 1).is_empty(), "Release filter")
	var visual = r.repository.query("en", 1).filter(func(q): return q.type == "image_choice" and q.image_key == null)[0]
	var bad = visual.duplicate(true)
	bad.options[0].image_key = "../outside"
	check(not r.repository.validate(bad, "en", 1), "Reject path traversal")
	bad = visual.duplicate(true)
	bad.options[0].image_key = "missing_icon"
	check(not r.repository.validate(bad, "en", 1), "Reject missing resource")
	bad = visual.duplicate(true)
	bad.options[0].image_key = bad.options[1].image_key
	check(not r.repository.validate(bad, "en", 1), "Reject duplicate image")
	bad = visual.duplicate(true)
	bad.type_label = "句子翻译"
	check(not r.repository.validate(bad, "en", 1), "Reject low-grade sentence")
	bad = visual.duplicate(true)
	bad.status = "published"
	check(not r.repository.validate(bad, "en", 1), "Published item requires curriculum and review metadata")
	var l = Learning.new()
	var q = r.repository.query("en", 1)[0]
	check(Policy.target(l, 1, "en", true) == 0, "No data: basic")
	for i in range(4):
		l.record("a", q, i, 1, "answer", true, true)
	check(Policy.target(l, 1, "en", true) == 1, "Four independent: intermediate")
	for i in range(4,6):
		l.record("a", q, i, 1, "answer", true, true)
	check(Policy.target(l, 1, "en", true) == 2, "Six independent: challenge")
	check(Policy.target(l, 1, "en", false) == 0 and Policy.target(l, 2, "en", true) == 0 and Policy.target(l, 1, "math", true) == 0, "Off and scoped")
	l.record("a", q, 7, 1, "hint")
	l.record("a", q, 7, 2, "answer", true, false)
	check(Policy.target(l, 1, "en", true) == 0, "Hinted answer lowers difficulty")
	l.record("a", q, 8, 1, "answer", false)
	check(l.due(1,"en","a").is_empty() and l.due(1,"en","b").has(q.id), "Due next run, not current")
	l.review(q, true)
	check(l.pending(1,"en").is_empty() and l.due(1,"en","b").has(q.id), "Book correct schedules followup")
	l.record("b", q, 9, 1, "answer", true, true)
	check(l.was_revisit("b",9) and l.due(1,"en","c").is_empty(), "Independent revisit clears followup")
	# On a later run, a due question takes the room entrance, followed by a same-knowledge variant.
	var missed_run = Run.new()
	missed_run.initialize()
	var old_question = missed_run.repository.query("en", 1)[0]
	missed_run.learning.record("older", old_question, 1, 1, "answer", false)
	missed_run.start(1, 10, "en")
	check(missed_run.questions.current.id == old_question.id, "Due first in next run")
	missed_run.submit(missed_run.questions.instance_id, missed_run.questions.attempt_id, old_question.correct_option_id)
	missed_run.continue_after(missed_run.questions.instance_id, missed_run.questions.attempt_id)
	check(missed_run.questions.current.knowledge_id == old_question.knowledge_id and missed_run.questions.current.id != old_question.id, "Same-knowledge variant")
	var folder = "user://m3_test_" + str(Time.get_ticks_usec())
	var save = Save.new(folder)
	# A v1 M2 archive lacking new fields must load safely.
	var old = {"settings":{"schema":1},"profile":{"grade":3},"learning_records":{"records":{},"progress":{}},"run_checkpoint":{}}
	check(save.save(old), "Old format write")
	var game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	check(game.run.profile.default_grade == 3 and game.run.profile.overrides.is_empty(), "Old profile read")
	check(click(game,"三年级") and click(game,"各科设置"), "Settings via UI")
	check(click(game,"英语 · 跟随年级") and click(game,"一年级"), "Set English grade 1")
	check(click(game,"数学 · 跟随年级") and click(game,"二年级"), "Set Math grade 2")
	check(click(game,"难度自动调整：开"), "Turn off adaptive")
	check(click(game,"返回"), "Back to subjects")
	check(game.run.profile.effective_grade("zh") == 3 and game.run.profile.effective_grade("en") == 1 and game.run.profile.effective_grade("math") == 2, "Independent grade selections")
	game.free()
	game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	check(game.run.profile.effective_grade("en") == 1 and not game.run.profile.adaptive, "Settings persisted")
	check(click(game,"三年级") and click(game,"英语 · 一年级"), "Start configured English")
	r = game.run
	check(r.profile.grade == 1 and r.subject == "en" and r.questions.current.type == "image_choice", "Configured grade, first visual question")
	game.handle_intent("pause", [])
	var checkpoint_before = game.archive()
	game.free()
	game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	r = game.run
	check(game.archive() == checkpoint_before and game.parked_checkpoints["en:1"].grade == 1 and r.profile.default_grade == 3, "Configured grade checkpoint exact")
	check(click(game, "继续冒险 · 一年级 英语 第1关"), "Resume configured grade")
	var used = {}
	var pictures = 0
	while r.state.phase == "quiz" and used.size() < 16:
		var current = r.questions.current
		check(current.grade == 1 and current.subject == "en" and current.difficulty == "basic" and not used.has(current.id), "Fixed basic grade and subject")
		used[current.id] = true
		if current.type == "image_choice":
			pictures += 1
		var b: Button
		if Rules.is_entry(current):
			var field = find_field(game.panel.content)
			check(field != null, "Entry field found")
			field.text = Rules.solution(current)
			field.text_changed.emit(field.text)
		for candidate in buttons(game.panel.content):
			if (candidate.text == "提交答案" if Rules.is_entry(current) else candidate.get_meta("option_id", "") == current.correct_option_id):
				b = candidate
		if b == null:
			check(false, "Answer button exists")
			break
		if not Rules.is_entry(current):
			var o = current.options.filter(func(a): return a.id == current.correct_option_id)[0]
			if o.get("image_key") != null:
				check(b.icon != null and b.text.is_empty(), "Icon button without answer text")
		b.pressed.emit()
		b.pressed.emit()
		check(r.state.phase == "feedback_correct", "Correct picture/text via UI")
		if not click(game,"下一题"):
			check(false,"Continue")
			break
		if r.state.phase == "reward":
			buttons(game.panel.content)[0].pressed.emit()
	check(r.state.phase == "end" and used.size() >= 11 and pictures >= 2, "Full configured grade run, visual questions and no repeat")
	game.free()
	print("M3 CHECKS ", checks, " FAILURES ", failures)
	quit(0 if failures == 0 else 1)
