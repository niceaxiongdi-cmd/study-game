extends SceneTree

# Run from the project root:
# godot --headless --path . --script res://tests/m0_smoke.gd
# Exercises actual main-scene callbacks. This is not a visual/layout test.
const MainScene = preload("res://scenes/main.tscn")
const SUBJECTS = ["语文", "数学", "英语"]
const VOCAB_TYPES = ["单词认读", "单词匹配", "颜色单词", "数字单词"]

var failed = false
var hint_checked = false

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> bool:
	if not condition:
		printerr("FAIL: ", message)
		failed = true
	return condition

func buttons(node: Node) -> Array:
	var result = []
	if node is Button:
		result.append(node)
	for child in node.get_children():
		result.append_array(buttons(child))
	return result

func press_text(game, label: String) -> bool:
	for button in buttons(game.content):
		if button.text == label:
			button.pressed.emit()
			return true
	return check(false, "Button not found: " + label)

func _run() -> void:
	var game = MainScene.instantiate()
	root.add_child(game)
	await process_frame
	for grade in range(1, 7):
		var passed: bool = await run_grade(game, grade)
		if not passed:
			quit(1)
			return
		game.show_grade_menu()
		await process_frame
	if not check(hint_checked, "No hint reward was encountered during six runs"):
		quit(1)
		return
	print("PASS: all six grades completed; wrong/retry, hints, rewards, boss, review and repeat submission checked.")
	quit(1 if failed else 0)

func run_grade(game, grade: int) -> bool:
	seed(1000 + grade)
	game.rng.seed = 2000 + grade
	if not press_text(game, game.GRADE_NAMES[grade - 1]):
		return false
	await process_frame
	if not check(game.mode == "quiz" and game.selected_grade == grade, "Grade selection"):
		return false
	var seen = {}
	var boss_subjects = []
	var mistakes = 0
	var rewards_selected = 0
	while game.mode == "quiz" and game.completed < 16:
		var question: Dictionary = game.quiz
		if not check(question["grade"] == grade and SUBJECTS.has(question["subject"]), "Grade/subject scope"):
			return false
		if grade <= 2 and question["subject"] == "英语":
			if not check(VOCAB_TYPES.has(question["type"]), "Low-grade English vocabulary only"):
				return false
		if not check(not seen.has(question["prompt"]), "Repeated question"):
			return false
		seen[question["prompt"]] = true
		if game.room == 5:
			boss_subjects.append(question["subject"])
		var before_completed: int = game.completed
		var before_stars: int = game.stars
		var before_progress: int = game.room_progress
		var prompt: String = question["prompt"]
		var correct_value: String = question["options"][question["answer"]]
		if mistakes == 0:
			var wrong_index: int = (int(question["answer"]) + 1) % 3
			if not press_text(game, question["options"][wrong_index]):
				return false
			if not check(game.mode == "feedback" and game.completed == before_completed and game.stars == before_stars and game.room_progress == before_progress, "Wrong answer changed progress"):
				return false
			game.after_feedback()
			if not check(game.mode == "feedback" and game.quiz["prompt"] == prompt, "Wrong feedback accepted continue"):
				return false
			mistakes += 1
			if not press_text(game, "我学会了，重新选择"):
				return false
			if not check(game.quiz["prompt"] == prompt and game.quiz["options"][game.quiz["answer"]] == correct_value, "Retry changed question/answer"):
				return false
		if game.hints_left > 0:
			var before_hints: int = game.hints_left
			if not press_text(game, "使用提示卷轴（排除一个错误选项）"):
				return false
			if not check(game.hints_left == before_hints - 1 and game.hidden_option != correct_value and not game.hidden_option.is_empty(), "Hint behavior"):
				return false
			game.use_hint()
			if not check(game.hints_left == before_hints - 1, "Repeated hint spent twice"):
				return false
			hint_checked = true
		if not press_text(game, correct_value):
			return false
		if not check(game.mode == "feedback" and game.completed == before_completed + 1 and game.room_progress == before_progress + 1, "Correct answer did not advance exactly once"):
			return false
		var earned_stars: int = game.stars
		game.answer(int(game.quiz["answer"]))
		if not check(game.completed == before_completed + 1 and game.stars == earned_stars, "Duplicate answer settled twice"):
			return false
		if not press_text(game, "继续冒险"):
			return false
		if game.mode == "quiz":
			var next_prompt: String = game.quiz["prompt"]
			var used_count: int = game.used_prompts.size()
			game.after_feedback()
			if not check(game.quiz["prompt"] == next_prompt and game.used_prompts.size() == used_count, "Duplicate continue skipped a question"):
				return false
		if game.mode == "reward":
			var options: Array = buttons(game.content)
			if not check(options.size() == 3, "Reward choices count"):
				return false
			var chosen: Button = options[0]
			for option in options:
				if option.text.begins_with("提示卷轴"):
					chosen = option
					break
			var before_room: int = game.room
			chosen.pressed.emit()
			var earned_upgrades: int = game.upgrades.size()
			game.select_reward("提示卷轴")
			if not check(game.room == before_room + 1 and game.upgrades.size() == earned_upgrades, "Duplicate reward settled twice"):
				return false
			rewards_selected += 1
		await process_frame
	if not check(game.mode == "end" and game.completed >= 11 and game.completed <= 15, "Full run completion count"):
		return false
	if not check(rewards_selected == 4 and boss_subjects.size() == 3 and boss_subjects.has("语文") and boss_subjects.has("数学") and boss_subjects.has("英语"), "Room/Boss schedule"):
		return false
	if not check(game.errors.size() == 1 and game.first_try_correct == game.completed - 1, "Summary counts"):
		return false
	var completed: int = game.completed
	if not press_text(game, "复习 1 道需要巩固的题目"):
		return false
	if not check(game.mode == "review", "Review entry"):
		return false
	if not press_text(game, "下一条"):
		return false
	if not check(game.mode == "end" and game.completed == completed, "Review changed results"):
		return false
	print("PASS grade ", grade, ": ", completed, " questions")
	return true
