extends RefCounted
const Rewards = preload("res://scripts/roguelite/reward_service.gd")
static func render(ui, v: Dictionary) -> void:
	ui.add_label("选择一种星芽祝福", 20, Color("#ffda88"))
	ui.add_label("不同祝福提供学习辅助或星星奖励，不会跳过题目。", 13)
	var choices = ui.row()
	for id in v["offer"]:
		ui.add_button(Rewards.LABELS[id], "reward", [v["offer_id"], id], choices)
