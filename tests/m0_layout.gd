extends SceneTree
# Visual integration checks for M1 components; launch with actual renderer.
const MainScene = preload("res://scenes/main.tscn")
const Repo = preload("res://scripts/learning/question_repository.gd")
const SCREEN := Rect2(0, 0, 640, 360)
var failures: Array[String] = []
var checks := 0
var longest: Dictionary = {}
var longest_length := -1

func _initialize() -> void:
	call_deferred("_run")

func inspect(game, context: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	checks += 1
	check_controls(game.panel.overlay, context)

func check_controls(node: Node, context: String) -> void:
	if node is Control and node.is_visible_in_tree():
		var bounds: Rect2 = node.get_global_rect()
		if not SCREEN.grow(1.0).encloses(bounds):
			failures.append("%s: %s outside 640x360: %s" % [context, node.get_class(), bounds])
	for child in node.get_children():
		check_controls(child, context)

func screenshot(name: String) -> void:
	var folder := ProjectSettings.globalize_path("res://.godot/m1_visual")
	DirAccess.make_dir_recursive_absolute(folder)
	var size := root.size
	var path := folder.path_join("%dx%d_%s.png" % [size.x, size.y, name])
	var picture := root.get_texture().get_image()
	if picture == null or picture.is_empty() or picture.save_png(path) != OK:
		failures.append("Screenshot failed: " + name)
	else:
		print("SCREENSHOT ", path)

func _run() -> void:
	print("DISPLAY ", DisplayServer.screen_get_size(), " DPI ", DisplayServer.screen_get_dpi(), " WINDOW ", root.size)
	var game = MainScene.instantiate()
	root.add_child(game)
	await inspect(game, "grade menu")
	screenshot("grade_menu")
	var repository = game.run.repository
	var v = game.run.snapshot()
	v["phase"] = "quiz"
	v["hints"] = 1
	for grade in range(1, 7):
		v["grade"] = grade
		for subject in Repo.SUBJECTS:
			for question in repository.query(subject, grade):
				v["question"] = question
				game.panel.render(v)
				await inspect(game, "grade %d %s %s" % [grade, subject, question["prompt"]])
				var count = 0
				for option in question["options"]:
					count += String(option["text"]).length()
				if count > longest_length:
					longest_length = count
					longest = question
	v["grade"] = longest["grade"]
	v["question"] = longest
	game.panel.render(v)
	await inspect(game, "longest options")
	screenshot("long_question")
	for phase in ["feedback_wrong", "feedback_correct", "reward", "end", "review"]:
		v["phase"] = phase
		v["offer"] = ["first_star", "practice_star", "hint_scroll"]
		v["mistake_count"] = 1
		v["review_question"] = longest
		game.panel.render(v)
		await inspect(game, phase)
		screenshot(phase)
	print("CHECKS ", checks, " FAILURES ", failures.size())
	for i in range(mini(failures.size(), 16)):
		printerr(failures[i])
	quit(0 if failures.is_empty() else 1)
