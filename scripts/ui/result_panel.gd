extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
const Feedback = preload("res://scripts/ui/feedback_panel.gd")
static func render(ui, v: Dictionary) -> void:
	if v["phase"] == "review":
		var q = v["review_question"]
		ui.add_label("再看看 %d / %d" % [v["review_index"] + 1, v["mistake_count"]], 15, Color("#ffda88"))
		ui.add_answer_visual(q, q["prompt"] + "  答案：" + Feedback.solution(q), 15)
		ui.add_label(q["explanation"], 14)
		ui.add_button("下一条", "next_review", [v["review_index"]])
		return
	var s = v["summary"]
	ui.add_label(Repo.LABELS[v["subject"]] + " · 闯关成功！", 20, Color("#ffda88"))
	ui.add_label("做完 %d 题 · 星星 %d 颗" % [v["completed"], v["stars"]], 15)
	ui.add_label("自己一次答对 %d / %d 题 · 用过提示 %d 题 · 改对 %d 题" % [v["independent"], v["completed"], s.hinted, s.corrected], 12)
	var choices = ui.row()
	if v["mistake_count"] > 0:
		ui.add_button("看看错题", "review", [], choices)
	ui.add_button("再玩一局", "start", [v["grade"], v["subject"]], choices)
	ui.add_button("回首页", "menu", [], choices)

static func history(ui, v: Dictionary) -> void:
	var t = v["history"]
	ui.add_label(Profile.NAMES[v["subject_grades"].get(v["history_subject"], v["default_grade"]) - 1] + " · " + Repo.LABELS.get(v["history_subject"], "") + " 学习记录", 18, Color("#ffda88"))
	ui.add_label("一共做完 %d 题 · 自己一次答对 %d 题" % [t.completed, t.independent], 15)
	ui.add_label("用过提示 %d 次 · 还有 %d 道错题要复习" % [t.hints, t.pending], 14)
	ui.add_button("回首页", "menu", [])
