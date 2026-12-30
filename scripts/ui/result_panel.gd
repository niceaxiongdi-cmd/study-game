extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
const Feedback = preload("res://scripts/ui/feedback_panel.gd")
static func render(ui, v: Dictionary) -> void:
	if v["phase"] == "review":
		var q = v["review_question"]
		ui.add_label("复习 %d / %d · %s" % [v["review_index"] + 1, v["mistake_count"], Repository.LABELS[q["subject"]]], 15, Color("#ffda88"))
		ui.add_label(q["prompt"] + "  答案：" + Feedback.solution(q), 15)
		ui.add_label(q["explanation"], 14)
		ui.add_button("下一条", "next_review", [v["review_index"]])
		return
	ui.add_label("知识森林守护成功！", 21, Color("#ffda88"))
	ui.add_label("完成 %d 题 · 首次答对 %d 题 · 收集 %d 颗星星" % [v["completed"], v["first_try"], v["stars"]], 15)
	if v["mistake_count"] == 0:
		ui.add_label("本轮暂无需要复习的题目。", 14)
	else:
		ui.add_button("复习 %d 道需要巩固的题目" % v["mistake_count"], "review", [])
	var choices = ui.row()
	ui.add_button("继续" + Profile.NAMES[v["grade"] - 1] + "冒险", "start", [v["grade"]], choices)
	ui.add_button("更换年级", "menu", [], choices)
