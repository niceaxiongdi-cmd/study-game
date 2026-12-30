extends SceneTree

# Run with the normal Windows renderer (not --headless).
# Screenshots are kept under the ignored .godot/m0_visual directory.
const MainScene = preload("res://scenes/main.tscn")
const Bank = preload("res://scripts/question_bank.gd")
const SUBJECTS = ["语文", "数学", "英语"]
const SCREEN := Rect2(0, 0, 640, 360)
var failures: Array[String] = []
var checks := 0
var longest: Dictionary = {}
var longest_length := -1

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func check_controls(node: Node, context: String) -> void:
	if node is Control and node.is_visible_in_tree():
		var bounds: Rect2 = node.get_global_rect()
		if not SCREEN.grow(1.0).encloses(bounds):
			failures.append("%s: %s outside 640x360: %s" % [context, node.get_class(), bounds])
	for child in node.get_children():
		check_controls(child, context)

func inspect(game, context: String) -> void:
	await settle()
	checks += 1
	check_controls(game.overlay, context)

func screenshot(name: String) -> void:
	var folder := ProjectSettings.globalize_path("res://.godot/m0_visual")
	DirAccess.make_dir_recursive_absolute(folder)
	var size := root.size
	var path := folder.path_join("%dx%d_%s.png" % [size.x, size.y, name])
	var picture := root.get_texture().get_image()
	if picture == null or picture.is_empty():
		failures.append("Could not capture rendered viewport: " + name)
		return
	if picture.save_png(path) != OK:
		failures.append("Could not save screenshot: " + name)
	else:
		print("SCREENSHOT ", path)

func _run() -> void:
	print("DISPLAY ", DisplayServer.screen_get_size(), " DPI ", DisplayServer.screen_get_dpi(), " WINDOW ", root.size)
	var game = MainScene.instantiate()
	root.add_child(game)
	await inspect(game, "grade menu")
	screenshot("grade_menu")
	for grade in range(1, 7):
		game.select_grade(grade)
		for subject in SUBJECTS:
			for question in Bank.for_subject(subject, grade):
				var context := "grade %d %s %s" % [grade, subject, question["prompt"]]
				game.quiz = question.duplicate(true)
				game.hidden_option = ""
				game.hints_left = 1
				game.show_question()
				await inspect(game, context)
				var option_length := 0
				for option in question["options"]:
					option_length += String(option).length()
				if option_length > longest_length:
					longest_length = option_length
					longest = question.duplicate(true)
	game.select_grade(int(longest["grade"]))
	game.quiz = longest.duplicate(true)
	game.hidden_option = ""
	game.hints_left = 1
	game.show_question()
	await inspect(game, "longest options")
	screenshot("long_question")
	game.answer((int(game.quiz["answer"]) + 1) % 3)
	await inspect(game, "wrong feedback")
	screenshot("feedback")
	game.show_question()
	game.answer(int(game.quiz["answer"]))
	await inspect(game, "correct feedback")
	game.enemies.clear()
	game.after_feedback()
	await inspect(game, "reward")
	screenshot("reward")
	game.finish()
	await inspect(game, "summary")
	screenshot("summary")
	game.start_review()
	await inspect(game, "review")
	screenshot("review")
	print("CHECKS ", checks, " FAILURES ", failures.size())
	for i in range(mini(failures.size(), 16)):
		printerr(failures[i])
	quit(0 if failures.is_empty() else 1)
