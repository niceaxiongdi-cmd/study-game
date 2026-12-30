extends SceneTree
# Original M0 workflow regression, updated to exercise the M1 scene's UI signals.
const Rules = preload("res://scripts/learning/answer_rules.gd")
const MainScene = preload("res://scenes/main.tscn")
const Repo = preload("res://scripts/learning/question_repository.gd")
var failures = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	return ok

func buttons(node: Node) -> Array:
	var result = []
	if node is Button:
		result.append(node)
	for child in node.get_children():
		result.append_array(buttons(child))
	return result

func entry_field(node: Node):
	if node is LineEdit:
		return node
	for child in node.get_children():
		var field = entry_field(child)
		if field != null:
			return field
	return null

func prepare_entry(game, value: String) -> bool:
	var field = entry_field(game.panel.content)
	if field == null:
		return check(false, "Entry field missing")
	field.text = value
	field.text_changed.emit(value)
	return true

func press(game, label: String) -> bool:
	for button in buttons(game.panel.content):
		if button.text == label or button.get_meta("option_text", "") == label:
			button.pressed.emit()
			return true
	return check(false, "Button not found: " + label)

func _run() -> void:
	var game = MainScene.instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	await process_frame
	for grade in range(1, 7):
		for subject in Repo.SUBJECTS:
			if not await play_grade(game, grade, subject):
				quit(1)
				return
			if not press(game, "回首页"):
				quit(1)
				return
			await process_frame
	print("PASS: 18 grade/subject combinations completed through UI signals; feedback, rewards, review and stale callback checked.")
	quit(1 if failures else 0)

func play_grade(game, grade: int, subject: String) -> bool:
	if not press(game, game.run.profile.NAMES[grade - 1]):
		return false
	if not press(game, Repo.LABELS[subject]):
		return false
	await process_frame
	var run = game.run
	var mistaken = false
	var seen = {}
	var offers = 0
	while run.state.phase == "quiz" and run.state.completed < 16:
		var q = run.questions.current
		if not check(q["grade"] == grade and q["subject"] == subject and not seen.has(q["id"]), "Question scope/unique"):
			return false
		seen[q["id"]] = true
		var answer = ""
		var wrong = ""
		var typed = Rules.is_entry(q)
		for o in q["options"]:
			if o["id"] == q["correct_option_id"]:
				answer = o["text"]
			else:
				wrong = o["text"]
		if not mistaken:
			if typed:
				if not prepare_entry(game, Rules.test_value(q, false)):
					return false
				wrong = "提交答案"
			if not press(game, wrong) or not check(run.state.phase == "feedback_wrong", "Wrong feedback"):
				return false
			if not press(game, "再试一次"):
				return false
			mistaken = true
		if run.rewards.hints_left > 0 and not run.questions.hinted:
			if not press(game, "给我一点提示" if typed else "帮我去掉一个错答案"):
				return false
		if typed:
			if not prepare_entry(game, Rules.solution(q)):
				return false
			answer = "提交答案"
		var old_button: Button
		for b in buttons(game.panel.content):
			if b.text == answer or b.get_meta("option_text", "") == answer:
				old_button = b
				break
		if old_button == null:
			return check(false, "Correct answer button missing")
		var before = run.state.completed
		old_button.pressed.emit()
		old_button.pressed.emit()
		if not check(run.state.completed == before + 1 and run.state.phase == "feedback_correct", "Only one attack for repeat click"):
			return false
		if not press(game, "下一题"):
			return false
		if run.state.phase == "reward":
			var choices = buttons(game.panel.content)
			if not check(choices.size() == 3, "Three rewards"):
				return false
			var selected: Button = choices[0]
			for b in choices:
				if b.text.begins_with("每关"):
					selected = b
					break
			selected.pressed.emit()
			offers += 1
		await process_frame
	if not check(run.state.phase == "end" and offers == 4 and run.state.completed >= 11 and run.state.completed <= 15, "Whole adventure"):
		return false
	if not press(game, "看看错题") or not press(game, "下一条"):
		return false
	if not check(run.state.phase == "end" and run.state.first_try_correct == run.state.completed - 1, "Summary"):
		return false
	print("PASS grade ", grade, " ", subject, ": ", run.state.completed, " questions")
	return true
