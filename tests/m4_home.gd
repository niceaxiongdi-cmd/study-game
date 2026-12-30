extends SceneTree
const Scene = preload("res://scenes/main.tscn")
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Save = preload("res://scripts/storage/save_service.gd")
var failures: Array[String] = []
var checks = 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
func click(game, label: String) -> bool:
	for b in game.panel.content.find_children("*", "Button", true, false):
		if b.text == label and not b.disabled:
			b.pressed.emit()
			return true
	return false
func answer(r) -> void:
	var q = r.questions.current
	r.submit(r.questions.instance_id, r.questions.attempt_id, Rules.test_value(q), Rules.is_entry(q))
func park(game) -> void:
	game.run.pause_run()
	check(click(game, "保存并返回主页"), "pause button exists")
func _run() -> void:
	var game = Scene.instantiate()
	var folder = "user://m4_home_test_" + str(Time.get_ticks_usec())
	game.save_path = folder
	root.add_child(game)
	await process_frame
	game.handle_intent("pick_grade", [1])
	game.handle_intent("start", [1, "zh"])
	var r = game.run
	answer(r)
	r.pause_run()
	var before = game.archive()
	check(click(game, "保存并返回主页"), "pause button exists")
	check(r.state.phase == "grade_menu" and game.archive() == before, "home with unchanged checkpoint")
	check(game.store.load_data() == before, "disk checkpoint preserved")
	check(game.presenter.enemies.is_empty(), "home removes battle visuals")
	check(click(game, "一年级"), "grade menu works with saved run")
	check(click(game, "学习记录"), "history accessible without replacing run")
	check(click(game, "语文") and game.archive().run_checkpoints == before.run_checkpoints, "history retains parked checkpoint")
	game.handle_intent("menu", [])
	check(click(game, "继续冒险 · 一年级 语文 第1关"), "continue entry")
	check(r.state.phase == "feedback_correct" and r.state.completed == 1 and game.parked_checkpoints.is_empty(), "resume same progress")
	check(not r.submit(r.questions.instance_id, r.questions.attempt_id, Rules.test_value(r.questions.current), Rules.is_entry(r.questions.current)), "no duplicate attack")
	r.pause_run()
	game.store.blocked = true
	click(game, "保存并返回主页")
	check(r.state.phase == "paused" and game.parked_checkpoints.is_empty(), "failed save stays paused")
	game.store.blocked = false
	click(game, "保存并返回主页")
	var first = game.parked_checkpoints["zh:1"].duplicate(true)
	click(game, "一年级")
	check(click(game, "数学"), "other subject starts without replacement prompt")
	check(r.state.phase == "quiz" and r.subject == "math" and game.parked_checkpoints["zh:1"] == first, "first subject intact")
	answer(r)
	park(game)
	var math = game.parked_checkpoints["math:1"].duplicate(true)
	click(game, "二年级")
	click(game, "语文")
	answer(r)
	park(game)
	var second = game.parked_checkpoints["zh:2"].duplicate(true)
	check(game.archive().run_checkpoints.size() == 3, "three independent checkpoints")
	check(game.store.load_data().run_checkpoints == game.archive().run_checkpoints, "all slots written atomically")
	# Fresh scene load must preserve all slots and show the last played adventure.
	game.free()
	game = Scene.instantiate()
	game.save_path = folder
	root.add_child(game)
	await process_frame
	r = game.run
	check(r.state.phase == "grade_menu" and game.parked_checkpoints.size() == 3, "fresh scene restores all slots")
	check(click(game, "继续冒险 · 二年级 语文 第1关"), "recent adventure shortcut")
	check(r.run_id == second.run_id and r.state.completed == 1, "resume other grade")
	park(game)
	click(game, "一年级")
	check(click(game, "语文 · 第1关"), "same subject and grade resumes from normal entry")
	check(r.run_id == first.run_id and r.state.completed == 1 and r.state.phase == "feedback_correct", "same grade exact checkpoint resumed")
	check(game.parked_checkpoints["math:1"] == math and game.parked_checkpoints["zh:2"] == second, "other slots unchanged")
	park(game)
	click(game, "二年级")
	click(game, "各科设置")
	click(game, "数学 · 跟随年级")
	click(game, "一年级")
	click(game, "返回")
	check(click(game, "数学 · 一年级 · 第1关"), "effective grade override resumes same slot")
	check(r.run_id == math.run_id and r.state.completed == 1, "override uses effective grade")
	# Finish only math; remaining slots must survive, and math can begin a fresh run.
	var guard = 0
	while r.state.phase != "end" and guard < 60:
		guard += 1
		if r.state.phase == "quiz":
			answer(r)
		elif r.state.phase == "feedback_correct":
			r.continue_after(r.questions.instance_id, r.questions.attempt_id)
		elif r.state.phase == "reward":
			r.choose_reward(r.rewards.offer_id, r.rewards.offer[0])
		else:
			break
	check(r.state.phase == "end" and not game.archive().run_checkpoints.has("math:1") and game.archive().run_checkpoints.size() == 2, "clear only completed run slot")
	game.handle_intent("start", [1, "math"])
	check(r.state.phase == "quiz" and r.run_id != math.run_id and r.state.completed == 0, "completed subject starts new adventure")
	park(game)
	game.handle_intent("clear", [])
	game.handle_intent("cancel_clear", [])
	check(game.parked_checkpoints.size() == 3, "cancel clear keeps all saved runs")
	game.handle_intent("clear", [])
	game.handle_intent("confirm_clear", [])
	check(game.parked_checkpoints.is_empty() and game.store.load_data().run_checkpoint.is_empty(), "confirmed clear deletes all runs")
	# Explicit v1 on-disk envelope, not a v2 fixture with an old-shaped payload.
	var old_folder = folder + "_old"
	var old_store = Save.new(old_folder)
	var old = before.duplicate(true)
	old.erase("run_checkpoints")
	old.erase("last_run_key")
	DirAccess.make_dir_recursive_absolute(old_store.path(""))
	var payload = Marshalls.variant_to_base64(old, false)
	var f = FileAccess.open(old_store.path("archive.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"payload":payload,"sha256":payload.sha256_text()}))
	f.close()
	game.free()
	game = Scene.instantiate()
	game.save_path = old_folder
	root.add_child(game)
	await process_frame
	check(game.parked_checkpoints.size() == 1 and game.parked_checkpoints["zh:1"] == first, "legacy v1 checkpoint migrated")
	check(click(game, "继续冒险 · 一年级 语文 第1关"), "legacy checkpoint playable")
	park(game)
	check(game.store.load_data().run_checkpoints.size() == 1, "persist migrated v2 checkpoint")
	print("HOME CHECKS ", checks, " FAILURES ", failures.size())
	for f_label in failures:
		printerr(f_label)
	quit(0 if failures.is_empty() else 1)
