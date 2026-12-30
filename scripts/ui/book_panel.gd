extends RefCounted
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repo = preload("res://scripts/learning/question_repository.gd")
const Feedback = preload("res://scripts/ui/feedback_panel.gd")
static func render(ui, v: Dictionary) -> void:
	var filter = v["book_knowledge"].get_slice(".", 2) if not v["book_knowledge"].is_empty() else "全部"
	if v["phase"] == "book_empty":
		ui.add_label("没有要复习的题啦！", 20, Color("#ffda88"))
		ui.add_label(Profile.NAMES[v["subject_grades"].get(v["book_subject"], v["default_grade"]) - 1] + Repo.LABELS[v["book_subject"]] + " · " + filter, 13)
		var r = ui.row()
		ui.add_button("换知识点", "book_filter", [], r)
		ui.add_button("回首页", "menu", [], r)
		return
	var q = v["book_question"]
	ui.add_label(Profile.NAMES[q.grade - 1] + Repo.LABELS[q.subject] + " · 错题本" + " · " + filter, 13, Color("#ffda88"))
	if v["phase"] == "book_question":
		ui.add_prompt(q, 16)
	else:
		ui.add_label(q.prompt, 15)
	if v["phase"] == "book_question":
		if Rules.is_entry(q):
			ui.add_entry(q, "book_text", [])
		else:
			var r = ui.row()
			for o in q.options:
				ui.add_choice(o, "book_answer", [o.id], r, 30)
	else:
		ui.add_answer_visual(q, ("答对啦！ " if v["book_correct"] else "再想想。 ") + Feedback.solution(q) + " · " + q.explanation, 13)
		
	var nav = ui.row()
	if v["phase"] == "book_feedback":
		ui.add_button("下一题" if v["book_correct"] else "再试一次", "book_next", [], nav, 28)
	ui.add_button("换知识点", "book_filter", [], nav, 28)
	ui.add_button("回首页", "menu", [], nav, 28)
