extends RefCounted
static func render(ui, v: Dictionary) -> void:
	var correct: bool = v["phase"] == "feedback_correct"
	var q = v["question"]
	ui.add_label("知识攻击成功！" if correct else "没关系，一起学习这个知识点！", 19, Color("#bce899") if correct else Color("#ffda88"))
	ui.add_label("正确答案：" + solution(q), 16)
	ui.add_label(q["explanation"], 15)
	ui.add_button("继续冒险" if correct else "我学会了，重新选择", "continue" if correct else "retry", [v["instance"], v["attempt"]])

static func solution(q: Dictionary) -> String:
	for option in q["options"]:
		if option["id"] == q["correct_option_id"]:
			return option["text"]
	return ""
