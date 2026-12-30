extends Node2D
const Run = preload("res://scripts/core/run_manager.gd")
const GamePanel = preload("res://scripts/ui/game_panel.gd")
const Presenter = preload("res://scripts/battle/battle_presenter.gd")
const Sfx = preload("res://scripts/battle/game_sfx.gd")
const Save = preload("res://scripts/storage/save_service.gd")

var run = Run.new()
var panel = GamePanel.new()
var presenter = Presenter.new()
var sfx = Sfx.new()
var last_phase = ""
var persistence_enabled = true
var save_path = "user://learning_v1"
var store
var notice = ""
var loading = true
var exit_failed = false
var parked_checkpoints: Dictionary = {}
var last_run_key = ""

func _ready() -> void:
	add_child(presenter)
	add_child(panel)
	add_child(sfx)
	panel.intent.connect(handle_intent)
	run.changed.connect(refresh)
	run.room_started.connect(presenter.start_room)
	run.attack_performed.connect(presenter.play_attack)
	run.initialize(OS.is_debug_build() and not "published-only" in OS.get_cmdline_user_args())
	if persistence_enabled:
		store = Save.new(save_path)
		var data = store.load_data()
		notice = store.error
		run.learning.restore(data.learning_records)
		run.profile.restore(data.profile, data.settings)
		load_checkpoints(data)
		get_tree().auto_accept_quit = false
	refresh()
	loading = false

# Each effective grade/subject has one independent unfinished adventure.
func slot_key(subject: String, grade: int) -> String:
	return "%s:%d" % [subject, grade]

func checkpoint_key(checkpoint: Dictionary) -> String:
	return slot_key(checkpoint.subject, checkpoint.grade)

func latest_key(slots: Dictionary) -> String:
	if slots.has(last_run_key):
		return last_run_key
	return "" if slots.is_empty() else String(slots.keys().back())

func load_checkpoints(data: Dictionary) -> void:
	var slots: Dictionary = data.get("run_checkpoints", {}).duplicate(true)
	# v1 archives had exactly one checkpoint. Migrate it without replacing other slots.
	if not data.has("run_checkpoints") and not data.run_checkpoint.is_empty():
		var old: Dictionary = data.run_checkpoint
		if old.get("subject") is String and old.get("grade") is int:
			slots[checkpoint_key(old)] = old
		else:
			notice = "上次的关卡打不开，学习记录还在。"
			store.blocked = true
			return
	for key in slots:
		var d = slots[key]
		var probe = Run.new()
		probe.repository = run.repository
		if not d is Dictionary or not d.get("subject") is String or not d.get("grade") is int or key != checkpoint_key(d) or not probe.restore_checkpoint(d.duplicate(true)):
			notice = "有一份关卡记录打不开，原记录已保留。"
			store.blocked = true
			continue
		parked_checkpoints[key] = probe.checkpoint()
	last_run_key = data.get("last_run_key", "")
	last_run_key = latest_key(parked_checkpoints)

func archive() -> Dictionary:
	var slots = parked_checkpoints.duplicate(true)
	var checkpoint = run.checkpoint()
	if not checkpoint.is_empty():
		slots[checkpoint_key(checkpoint)] = checkpoint
	var latest = checkpoint_key(checkpoint) if not checkpoint.is_empty() else latest_key(slots)
	# Keep the single-checkpoint field for inspection/tools; only the slot map drives v2 loading.
	return {"settings": {"schema": 1, "adaptive": run.profile.adaptive, "sound_enabled": run.profile.sound_enabled, "reduced_motion": run.profile.reduced_motion}, "profile": run.profile.data(), "learning_records": run.learning.data(), "run_checkpoints": slots, "last_run_key": latest, "run_checkpoint": slots.get(latest, {})}

func persist() -> bool:
	if not persistence_enabled:
		return true
	if store.save(archive()):
		notice = ""
		return true
	notice = store.error if not store.error.is_empty() else "旧记录需要先处理，暂时不能保存。"
	return false

func refresh() -> void:
	if not loading:
		persist()
	render_view()

func render_view() -> void:
	var view = run.snapshot()
	view["notice"] = notice
	view["exit_failed"] = exit_failed
	view["audio_available"] = sfx.sounds.size() == 2
	view["saved_run"] = not parked_checkpoints.is_empty()
	view["saved_rooms"] = {}
	for key in parked_checkpoints:
		view.saved_rooms[key] = parked_checkpoints[key].state.room
	if view.saved_run:
		var latest: Dictionary = parked_checkpoints[latest_key(parked_checkpoints)]
		view["saved_room"] = latest.state.room
		view["saved_grade"] = latest.grade
		view["saved_subject"] = latest.subject
	sfx.set_enabled(run.profile.sound_enabled)
	if not loading and last_phase != view.phase:
		if view.phase == "feedback_correct":
			sfx.play_cue("correct")
		elif view.phase == "feedback_wrong":
			sfx.play_cue("retry")
	last_phase = view.phase
	panel.render(view)
	presenter.set_view(view)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and persistence_enabled and not loading:
		save_exit()

func save_exit() -> void:
	if persist():
		get_tree().quit()
	else:
		exit_failed = true
		loading = true
		refresh()
		loading = false

# Returning home is a navigation action. Keep the paused checkpoint independent of menu state.
func save_home() -> void:
	if run.state.phase != "paused":
		return
	if not persist():
		render_view()
		return
	var checkpoint = run.checkpoint()
	last_run_key = checkpoint_key(checkpoint)
	parked_checkpoints[last_run_key] = checkpoint
	notice = "已保存，可以下次接着玩。"
	loading = true
	run.menu(true)
	loading = false

func resume_saved(key: String = "") -> void:
	if not run.state.phase in ["grade_menu", "subject_menu", "end"]:
		return
	var selected = latest_key(parked_checkpoints) if key.is_empty() else key
	if not parked_checkpoints.has(selected):
		return
	if not run.restore_checkpoint(parked_checkpoints[selected].duplicate(true)):
		notice = "这份关卡记录打不开，原记录已保留。"
		store.blocked = true
		render_view()
		return
	last_run_key = selected
	parked_checkpoints.erase(selected)
	run.resume_run()

func request_start(args: Array) -> void:
	if not run.state.phase in ["grade_menu", "subject_menu", "end"]:
		return
	var selected: String = args[1] if args.size() > 1 else run.subject
	var key = slot_key(selected, args[0])
	if parked_checkpoints.has(key):
		resume_saved(key)
	else:
		run.start(args[0], -1, selected)

func handle_intent(action: String, args: Array) -> void:
	match action:
		"pick_grade": run.pick_grade(args[0])
		"subject_settings": run.open_settings()
		"config_subject": run.config_subject(args[0])
		"subject_grade": run.set_subject_grade(args[0])
		"settings_back": run.settings_back()
		"adaptive": run.toggle_adaptive()
		"sound_toggle":
			if run.state.phase == "subject_settings":
				run.profile.sound_enabled = not run.profile.sound_enabled
				refresh()
		"motion_toggle":
			if run.state.phase == "subject_settings":
				run.profile.reduced_motion = not run.profile.reduced_motion
				refresh()
		"start": request_start(args)
		"continue_saved": resume_saved()
		"answer": run.submit(args[0], args[1], args[2])
		"answer_text": run.submit(args[0], args[1], args[2], true)
		"retry": run.retry(args[0], args[1])
		"hint": run.hint(args[0], args[1])
		"continue": run.continue_after(args[0], args[1])
		"reward": run.choose_reward(args[0], args[1])
		"menu": run.menu()
		"review": run.review()
		"next_review": run.next_review(args[0])
		"pause": run.pause_run()
		"resume": run.resume_run()
		"save_home": save_home()
		"save_exit": save_exit()
		"exit_unsaved": get_tree().quit()
		"book": run.open_book()
		"history": run.open_history()
		"history_pick": run.choose_history(args[0])
		"book_subject": run.choose_book(args[0])
		"book_answer": run.book_answer(args[0])
		"book_text": run.book_answer(args[0], true)
		"book_next": run.book_next()
		"book_filter": run.book_filter()
		"clear":
			if run.state.phase == "grade_menu":
				run.state.phase = "clear_confirm"
				loading = true
				refresh()
				loading = false
		"cancel_clear":
			if run.state.phase == "clear_confirm":
				run.state.phase = "grade_menu"
				loading = true
				refresh()
				loading = false
		"confirm_clear":
			if run.state.phase == "clear_confirm" and persistence_enabled:
				if store.save(store.empty(), true):
					run.learning.restore({})
					parked_checkpoints.clear()
					last_run_key = ""
					run.profile.restore({}, {})
					run.state.phase = "grade_menu"
					notice = "学习记录已清除。"
				else:
					notice = store.error
				loading = true
				refresh()
				loading = false
