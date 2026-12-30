extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
static func render(ui, v: Dictionary) -> void:
	if v["phase"] == "subject_settings":
		ui.add_label("各科学习年级", 20, Color("#ffda88"))
		var r = ui.row()
		for subject in Repo.SUBJECTS:
			var g = v["subject_grades"].get(subject, 0)
			ui.add_button(Repo.LABELS[subject] + " · " + (Profile.NAMES[g - 1] if g else "跟随年级"), "config_subject", [subject], r)
		var nav = ui.row()
		ui.add_button("难度自动调整：" + ("开" if v["adaptive"] else "关"), "adaptive", [], nav, 30)
		ui.add_button("返回", "settings_back", [], nav, 30)
		var access = ui.row()
		var sound = ui.add_button("音效：" + ("开" if v.get("sound_enabled", true) else "关") if v.get("audio_available", true) else "音效待安装", "sound_toggle", [], access, 29)
		sound.disabled = not v.get("audio_available", true)
		ui.add_button("少动效：" + ("开" if v.get("reduced_motion", false) else "关"), "motion_toggle", [], access, 29)
	elif v["phase"] == "subject_grade":
		ui.add_label(Repo.LABELS[v["configuring_subject"]] + "学几年级？", 19, Color("#ffda88"))
		for i in range(2):
			var r = ui.row()
			for j in range(3):
				var g = i * 3 + j + 1
				ui.add_button(Profile.NAMES[g - 1], "subject_grade", [g], r, 29)
		var nav = ui.row()
		ui.add_button("跟随我的年级", "subject_grade", [0], nav, 29)
		ui.add_button("返回", "settings_back", [], nav, 29)
	elif v["phase"] == "grade_menu":
		var has_saved = v.get("saved_run", false)
		ui.add_label("你上几年级？", 19 if has_saved else 20, Color("#ffda88"))
		if has_saved:
			ui.add_button("继续冒险 · %s %s 第%d关" % [Profile.NAMES[v.saved_grade - 1], Repo.LABELS[v.saved_subject], v.saved_room], "continue_saved", [], null, 29)
		for r in range(2):
			var row = ui.row()
			for c in range(3):
				var grade = r * 3 + c + 1
				ui.add_button(Profile.NAMES[grade - 1], "pick_grade", [grade], row, 29 if has_saved else 37)
	else:
		ui.add_label("今天学什么？" if v["phase"] == "subject_menu" else ("看哪一科？" if v["phase"] == "history_subject" else "复习哪一科？"), 20, Color("#ffda88"))
		var choices = ui.row()
		for subject in Repo.SUBJECTS:
			var g = v["subject_grades"].get(subject, v["default_grade"])
			var name = Repo.LABELS[subject] + (" · " + Profile.NAMES[g - 1] if g != v["default_grade"] else "")
			if v["phase"] == "subject_menu":
				var saved_room = v.get("saved_rooms", {}).get("%s:%d" % [subject, g], 0)
				if saved_room > 0:
					name += " · 第%d关" % saved_room
			ui.add_button(name, "start" if v["phase"] == "subject_menu" else ("history_pick" if v["phase"] == "history_subject" else "book_subject"), [g, subject] if v["phase"] == "subject_menu" else [subject], choices)
		var r = ui.row()
		if v["phase"] == "subject_menu":
			ui.add_button("错题本", "book", [], r)
			ui.add_button("学习记录", "history", [], r)
			ui.add_button("各科设置", "subject_settings", [], r)
		ui.add_button("返回", "menu", [], r)
