extends RefCounted
const Profile = preload("res://scripts/core/grade_profile.gd")
static func render(ui, _v: Dictionary) -> void:
	ui.add_label("选择学习年级", 19, Color("#ffda88"))
	ui.add_label("选择适合你的年级；每局只从该年级抽题。", 13)
	for r in range(2):
		var row = ui.row()
		for c in range(3):
			var grade = r * 3 + c + 1
			ui.add_button(Profile.NAMES[grade - 1], "start", [grade], row)
