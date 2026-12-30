extends RefCounted
const Rules = preload("res://scripts/learning/answer_rules.gd")
static func render(ui, v: Dictionary) -> void:
	var correct: bool = v["phase"] == "feedback_correct"
	var q = v["question"]
	ui.add_label("答对啦！" if correct else "没关系，再试一次！", 19, Color("#bce899") if correct else Color("#ffda88"))
	ui.add_answer_visual(q, ("参考答案：" if Rules.is_entry(q) else "答案是：") + solution(q), 16)
	ui.add_label(q["explanation"], 15)
	ui.add_button("下一题" if correct else "再试一次", "continue" if correct else "retry", [v["instance"], v["attempt"]])

static func solution(q: Dictionary) -> String:
	return Rules.solution(q)
