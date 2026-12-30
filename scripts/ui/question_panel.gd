extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
static func render(ui, v: Dictionary) -> void:
	var q = v["question"]
	ui.add_label(Profile.NAMES[v["grade"] - 1] + " · " + Repository.LABELS[q["subject"]] + " · " + q["type_label"], 15, Color("#ffda88"))
	ui.add_label(q["prompt"], 17)
	var choices = ui.row()
	for option in q["options"]:
		if option["id"] != v["hidden"]:
			ui.add_button(option["text"], "answer", [v["instance"], v["attempt"], option["id"]], choices)
	if v["hints"] > 0 and v["hidden"].is_empty():
		ui.add_button("使用提示卷轴（排除一个错误选项）", "hint", [v["instance"], v["attempt"]])
	else:
		ui.add_label("选出答案即可释放攻击，不用抢时间。", 12, Color("#a9c3bc"))
