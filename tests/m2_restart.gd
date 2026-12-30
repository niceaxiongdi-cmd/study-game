extends SceneTree
const Scene = preload("res://scenes/main.tscn")
var folder = "user://m2_restart_test"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	var args = OS.get_cmdline_user_args()
	if args.has("write"):
		# Only isolated test records, not the user's real save.
		game.store.save(game.store.empty(), true)
		game.run.state.phase = "grade_menu"
		game.parked_checkpoints = {}
		game.run.learning.restore({})
		game.handle_intent("pick_grade", [1])
		game.handle_intent("start", [1, "math"])
		var r = game.run
		game.handle_intent("answer", [r.questions.instance_id, r.questions.attempt_id, r.questions.current.correct_option_id])
		game.handle_intent("pause", [])
		print("RESTART WRITE: ", r.state.completed, " stars=", r.state.stars)
		game.handle_intent("save_home", [])
		if r.state.phase != "grade_menu" or game.parked_checkpoints.is_empty():
			quit(1)
			return
		# Save a second subject as the active checkpoint while math remains parked.
		game.handle_intent("pick_grade", [2])
		game.handle_intent("start", [2, "zh"])
		if r.state.phase != "quiz" or game.archive().run_checkpoints.size() != 2:
			quit(1)
			return
		game.save_exit()
	elif args.has("read"):
		var r = game.run
		var ok = r.state.phase == "grade_menu" and game.parked_checkpoints.size() == 2
		game.handle_intent("continue_saved", [])
		ok = ok and r.state.phase == "quiz" and r.subject == "zh" and r.profile.grade == 2
		game.handle_intent("pause", [])
		game.handle_intent("save_home", [])
		game.handle_intent("pick_grade", [1])
		game.handle_intent("start", [1, "math"])
		ok = ok and r.state.phase == "feedback_correct" and r.state.completed == 1 and r.state.stars == 1 and r.subject == "math" and r.profile.grade == 1
		ok = ok and not r.submit(r.questions.instance_id, r.questions.attempt_id, r.questions.current.correct_option_id)
		ok = ok and r.learning.summary(r.run_id).independent == 1 and r.state.stars == 1 and game.parked_checkpoints.has("zh:2")
		print("RESTART READ: ", "PASS" if ok else "FAIL")
		quit(0 if ok else 1)
	else:
		quit(1)
