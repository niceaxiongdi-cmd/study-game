extends RefCounted
const Rules = preload("res://scripts/learning/answer_rules.gd")
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
static func render(ui, v: Dictionary) -> void:
	var q = v["question"]
	ui.add_label(Repository.LABELS[q["subject"]] if v["grade"] <= 2 else Repository.LABELS[q["subject"]] + " · " + q["type_label"], 15, Color("#ffda88"))
	ui.add_prompt(q, 17)
	if Rules.is_entry(q):
		ui.add_entry(q, "answer_text", [v["instance"], v["attempt"]])
		if v.get("hinted", false):
			ui.add_label("小提示：" + q.hint_text, 14, Color("#ffda88"))
		elif v["hints"] > 0:
			ui.add_button("给我一点提示", "hint", [v["instance"], v["attempt"]], null, 26)
		else:
			ui.add_label("慢慢写，写好再提交。", 12, Color("#a9c3bc"))
		return
	var choices = ui.row()
	for option in q["options"]:
		if option["id"] != v["hidden"]:
			ui.add_choice(option, "answer", [v["instance"], v["attempt"], option["id"]], choices)
	if v["hints"] > 0 and v["hidden"].is_empty():
		ui.add_button("帮我去掉一个错答案", "hint", [v["instance"], v["attempt"]], null, 26)
	else:
		if q.type != "image_choice":
			ui.add_label("慢慢想，选一个答案。", 12, Color("#a9c3bc"))
