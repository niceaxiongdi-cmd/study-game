extends SceneTree
# Visual integration checks for M1 components; launch with actual renderer.
const MainScene = preload("res://scenes/main.tscn")
const Repo = preload("res://scripts/learning/question_repository.gd")
const SCREEN := Rect2(0, 0, 640, 360)
var failures: Array[String] = []
var checks := 0
var longest: Dictionary = {}
var longest_length := -1
var picture_question: Dictionary = {}
var picture_options: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func inspect(game, context: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	checks += 1
	check_controls(game.panel.overlay, context)
	check_controls(game.panel.top, context)

func check_controls(node: Node, context: String) -> void:
	if node is Control and node.is_visible_in_tree():
		var bounds: Rect2 = node.get_global_rect()
		if not SCREEN.grow(1.0).encloses(bounds):
			failures.append("%s: %s outside 640x360: %s" % [context, node.get_class(), bounds])
	for child in node.get_children():
		check_controls(child, context)

func screenshot(name: String) -> void:
	var folder := ProjectSettings.globalize_path("res://.godot/m4_visual")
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
	game.persistence_enabled = false
	root.add_child(game)
	await inspect(game, "grade menu")
	screenshot("grade_menu")
	var repository = game.run.repository
	var v = game.run.snapshot()
	v["audio_available"] = game.sfx.sounds.size() == 2
	v["phase"] = "quiz"
	v["hints"] = 1
	for grade in range(1, 7):
		v["grade"] = grade
		for subject in Repo.SUBJECTS:
			for question in repository.query(subject, grade):
				v["question"] = question
				if question.type == "image_choice" and question.subject == "en" and question.grade == 1:
					if question.image_key != null:
						picture_question = question
					else:
						picture_options = question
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
	for phase in ["feedback_wrong", "feedback_correct", "reward", "end", "review", "subject_menu", "book_subject", "book_question", "book_feedback", "book_empty", "paused", "clear_confirm", "history_subject", "history", "subject_settings", "subject_grade"]:
		v["phase"] = phase
		v["offer"] = ["first_star", "practice_star", "hint_scroll"]
		v["mistake_count"] = 1
		v["review_question"] = longest
		v["book_question"] = longest
		v["book_subject"] = longest["subject"]
		v["book_knowledge"] = ""
		v["configuring_subject"] = "en"
		v["subject_grades"] = {"en": 1}
		v["default_grade"] = 3
		if phase == "reward":
			v["grade"] = 1
			v["room"] = 1
			v["completed"] = 2
			v["stars"] = 2
			v["offer"] = ["first_star", "hint_scroll", "clear_star"]
		game.panel.render(v)
		game.presenter.set_view(v)
		await inspect(game, phase)
		screenshot(phase)
	v["phase"] = "grade_menu"
	v["saved_run"] = true
	v["saved_grade"] = 6
	v["saved_subject"] = "en"
	v["saved_room"] = 5
	game.panel.render(v)
	await inspect(game, "homepage with saved adventure")
	screenshot("saved_home")
	v["phase"] = "subject_menu"
	v["default_grade"] = 6
	v["subject_grades"] = {"en": 1, "math": 5}
	v["saved_rooms"] = {"en:1":5, "math:5":3, "zh:6":2}
	game.panel.render(v)
	await inspect(game, "multiple saved subject entries")
	screenshot("saved_subjects")
	v["saved_run"] = false
	v["saved_rooms"] = {}
	var typed_samples = []
	for subject in Repo.SUBJECTS:
		typed_samples.append(repository.query(subject, 1)[20])
	for item in [picture_question, picture_options] + typed_samples:
		v["question"] = item
		v["grade"] = 1
		v["subject"] = item.subject
		v["hidden"] = ""
		v["book_subject"] = item.subject
		v["book_question"] = item
		v["review_question"] = item
		for phase in ["quiz", "feedback_wrong", "feedback_correct", "book_question", "book_feedback", "review"]:
			v["phase"] = phase
			game.panel.render(v)
			game.presenter.set_view(v)
			await inspect(game, phase + " " + item.id)
			screenshot(phase + "_" + item.id)
	# Capture actual boss combat composition and measure renderer frame throughput.
	v["phase"] = "quiz"
	v["room"] = 5
	v["grade"] = 1
	v["subject"] = "math"
	v["question"] = typed_samples[1]
	game.panel.render(v)
	game.presenter.set_view(v)
	game.presenter.start_room([{"id": 0, "hp": 3, "max": 3, "boss": true}], Color.WHITE)
	await inspect(game, "boss encounter")
	screenshot("boss_encounter")
	var begin = Time.get_ticks_msec()
	for i in range(120):
		await process_frame
		await RenderingServer.frame_post_draw
	var elapsed = maxi(1, Time.get_ticks_msec() - begin)
	print("RENDER_SAMPLE frames=120 elapsed_ms=", elapsed, " fps=", 120000.0 / elapsed)
	game.presenter.play_attack({"id": 0, "hp": 2}, Color.WHITE)
	await inspect(game, "boss shield hit")
	screenshot("boss_hit")
	print("CHECKS ", checks, " FAILURES ", failures.size())
	for i in range(mini(failures.size(), 16)):
		printerr(failures[i])
	quit(0 if failures.is_empty() else 1)
