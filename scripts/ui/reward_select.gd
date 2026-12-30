extends RefCounted
const SIMPLE = {
	"first_star": "第1次答对\n多1颗星",
	"practice_star": "每答完2题\n多1颗星",
	"clear_star": "过1关\n多3颗星",
	"hint_scroll": "每关帮1次\n给一个小提示"
}
static func render(ui, v: Dictionary) -> void:
	ui.add_label("选一个小礼物", 22, Color("#ffda88"))
	ui.add_label("选你喜欢的！", 14)
	var choices = ui.row()
	for id in v["offer"]:
		ui.add_button(SIMPLE[id], "reward", [v["offer_id"], id], choices)
