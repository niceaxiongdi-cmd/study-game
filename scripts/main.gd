extends Node2D

const Bank = preload("res://scripts/question_bank.gd")
const FLOOR_Y = 178.0
const TOTAL_ROOMS = 5
const GRADE_NAMES = ["一年级", "二年级", "三年级", "四年级", "五年级", "六年级"]
const PLAYER_ART = [
	"..HHHH..",
	".HHHHHH.",
	".HSSSSH.",
	".HSEESH.",
	"..SSSS..",
	".CCWWCC.",
	"CCWWWWCC",
	".CWWWWC.",
	"..BBBB..",
	"..B..B..",
	".KK..KK."
]
const PLAYER_COLORS = {
	"H": Color("#467c84"), "S": Color("#ffddaf"), "E": Color("#26344a"),
	"C": Color("#f1b94e"), "W": Color("#e4f4d3"), "B": Color("#425b82"), "K": Color("#252f45")
}

var rng = RandomNumberGenerator.new()
var font = SystemFont.new()
var room = 1
var selected_grade = 1
var pos = Vector2(150, FLOOR_Y)
var facing = 1
var attack_timer = 0.0
var attack_target = Vector2.ZERO
var attack_color = Color("#ffda88")
var time = 0.0
var enemies = []
var particles = []
var mode = "quiz"
var feedback_correct = false
var quiz = {}
var subjects = []
var used_prompts = []
var completed = 0
var first_try_correct = 0
var question_mistake = false
var hidden_option = ""
var hints_left = 0
var room_progress = 0
var stars = 0
var errors = []
var upgrades = []
var review_index = 0
var overlay: PanelContainer
var content: VBoxContainer

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	rng.randomize()
	build_ui()
	show_grade_menu()

func build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)
	overlay = PanelContainer.new()
	overlay.position = Vector2(12, 197)
	overlay.size = Vector2(616, 155)
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#202e40")
	style.border_color = Color("#f1c66b")
	style.set_border_width_all(2)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	overlay.add_theme_stylebox_override("panel", style)
	canvas.add_child(overlay)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	overlay.add_child(content)
	overlay.hide()

func show_grade_menu() -> void:
	mode = "grade_menu"
	enemies.clear()
	particles.clear()
	attack_timer = 0.0
	room = 1
	completed = 0
	stars = 0
	clear_content()
	add_label("选择学习年级", 19, Color("#ffda88"))
	add_label("选择适合你的年级；每局只从该年级抽题。", 13)
	for row_index in range(2):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		content.add_child(row)
		for column in range(3):
			var grade = row_index * 3 + column + 1
			add_button(GRADE_NAMES[grade - 1], select_grade.bind(grade), row)
	overlay.show()

func select_grade(grade: int) -> void:
	if grade < 1 or grade > GRADE_NAMES.size():
		return
	selected_grade = grade
	start_run()

func start_run() -> void:
	room = 1
	completed = 0
	first_try_correct = 0
	stars = 0
	used_prompts.clear()
	attack_color = Color("#ffda88")
	errors.clear()
	upgrades.clear()
	subjects = ["语文", "数学", "英语"]
	subjects.shuffle()
	load_room()

func load_room() -> void:
	room_progress = 0
	hints_left = upgrades.count("提示卷轴")
	pos = Vector2(150, FLOOR_Y)
	attack_timer = 0.0
	enemies.clear()
	particles.clear()
	if room == TOTAL_ROOMS:
		enemies.append({"x": 440.0, "hp": 3, "max": 3, "boss": true, "hit": 0.0})
	else:
		for i in range(rng.randi_range(2, 3)):
			enemies.append({"x": 355.0 + i * 82.0 + rng.randf_range(-12, 12), "hp": 1, "max": 1,
				"boss": false, "hit": 0.0})
	open_quiz()

func _physics_process(delta: float) -> void:
	time += delta
	attack_timer = maxf(0, attack_timer - delta)
	for enemy in enemies:
		enemy["hit"] = maxf(0, enemy["hit"] - delta)
		if not enemy.get("defeated", false):
			# 演出自动推进；没有操作要求，也不发生自动扣血。
			enemy["x"] = move_toward(enemy["x"], 340.0 if enemy["boss"] else 305.0 + enemies.find(enemy) * 72.0, 12.0 * delta)
	for p in particles:
		p["life"] -= delta
		p["pos"] += p["vel"] * delta
		p["vel"] += Vector2(0, 120) * delta
	particles = particles.filter(func(p): return p["life"] > 0)
	queue_redraw()

func do_attack() -> void:
	if enemies.is_empty():
		return
	var enemy = enemies[0]
	attack_timer = 0.42
	attack_target = Vector2(enemy["x"], FLOOR_Y - 19)
	enemy["hp"] -= 1
	enemy["hit"] = 0.42
	burst(attack_target, attack_color)
	if enemy["hp"] <= 0:
		enemies.remove_at(0)
	room_progress += 1

func burst(at: Vector2, color: Color) -> void:
	for i in range(9):
		particles.append({"pos": at, "vel": Vector2(rng.randf_range(-65, 65), rng.randf_range(-100, -20)),
			"life": rng.randf_range(0.2, 0.45), "color": color})

func clear_content() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

func add_label(value: String, size: int, color: Color = Color("#eef2df")) -> void:
	var label = Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 580
	content.add_child(label)

func add_button(value: String, action: Callable, parent: Container = null) -> void:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = 37
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 15)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color("#3b5367")
	normal.set_border_width_all(1)
	normal.border_color = Color("#77908d")
	var hover = normal.duplicate()
	hover.bg_color = Color("#537a79")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.pressed.connect(action)
	if parent == null:
		content.add_child(button)
	else:
		parent.add_child(button)

func open_quiz() -> void:
	var subject: String = subjects[room_progress % 3] if room == TOTAL_ROOMS else subjects[(room - 1) % 3]
	var grade_pool = Bank.for_subject(subject, selected_grade)
	if grade_pool.is_empty():
		mode = "grade_menu"
		clear_content()
		add_label("此年级暂时没有对应学科题目", 17, Color("#ffda88"))
		add_label("不会自动换成高年级的题目。", 14)
		add_button("返回年级选择", show_grade_menu)
		return
	var candidates = grade_pool.filter(func(q): return not used_prompts.has(q["prompt"]))
	if candidates.is_empty():
		candidates = grade_pool
	quiz = candidates[rng.randi_range(0, candidates.size() - 1)].duplicate(true)
	used_prompts.append(quiz["prompt"])
	question_mistake = false
	hidden_option = ""
	show_question()

func show_question() -> void:
	mode = "quiz"
	feedback_correct = false
	# 每次重试也会打乱选项位置，避免通过按钮位置记忆。
	var solution = quiz["options"][quiz["answer"]]
	quiz["options"].shuffle()
	quiz["answer"] = quiz["options"].find(solution)
	clear_content()
	add_label(GRADE_NAMES[selected_grade - 1] + " · " + quiz["subject"] + " · " + quiz.get("type", "知识挑战"), 15, Color("#ffda88"))
	add_label(quiz["prompt"], 17)
	var choices = HBoxContainer.new()
	choices.add_theme_constant_override("separation", 7)
	content.add_child(choices)
	for i in range(quiz["options"].size()):
		if quiz["options"][i] != hidden_option:
			add_button(quiz["options"][i], answer.bind(i), choices)
	if hints_left > 0 and hidden_option.is_empty():
		add_button("使用提示卷轴（排除一个错误选项）", use_hint)
	else:
		add_label("选出答案即可释放攻击，不用抢时间。", 12, Color("#a9c3bc"))
	overlay.show()

func use_hint() -> void:
	if mode != "quiz" or hints_left <= 0 or not hidden_option.is_empty():
		return
	var wrong_options = []
	for index in range(quiz["options"].size()):
		if index != quiz["answer"]:
			wrong_options.append(quiz["options"][index])
	if wrong_options.is_empty():
		return
	hidden_option = wrong_options[rng.randi_range(0, wrong_options.size() - 1)]
	hints_left -= 1
	show_question()

func answer(index: int) -> void:
	if mode != "quiz":
		return
	if index < 0 or index >= quiz["options"].size() or quiz["options"][index] == hidden_option:
		return
	mode = "feedback"
	var correct: bool = index == quiz["answer"]
	feedback_correct = correct
	clear_content()
	if correct:
		completed += 1
		if not question_mistake:
			first_try_correct += 1
			stars += upgrades.count("首答星光")
		if completed % 2 == 0:
			stars += upgrades.count("练习星光")
		stars += 1
		do_attack()
		if enemies.is_empty():
			stars += 3 * upgrades.count("通关星光")
		add_label("知识攻击成功！", 19, Color("#bce899"))
	else:
		if not question_mistake:
			errors.append(quiz.duplicate(true))
		question_mistake = true
		add_label("没关系，一起学习这个知识点！", 19, Color("#ffda88"))
	add_label("正确答案：" + quiz["options"][quiz["answer"]], 16)
	add_label(quiz["explain"], 15)
	if correct:
		add_button("继续冒险", after_feedback)
	else:
		add_button("我学会了，重新选择", retry_question)

func retry_question() -> void:
	if mode != "feedback" or feedback_correct:
		return
	show_question()

func after_feedback() -> void:
	if mode != "feedback" or not feedback_correct:
		return
	if not enemies.is_empty():
		open_quiz()
		return
	if room >= TOTAL_ROOMS:
		finish()
		return
	mode = "reward"
	clear_content()
	add_label("选择一种星芽祝福", 20, Color("#ffda88"))
	add_label("不同祝福提供学习辅助或星星奖励，不会跳过题目。", 13)
	var rewards = ["首答星光", "练习星光", "通关星光", "提示卷轴"]
	var descriptions = {
		"首答星光": "首答星光 · 首答+1星",
		"练习星光": "练习星光 · 每2题+1星",
		"通关星光": "通关星光 · 清房+3星",
		"提示卷轴": "提示卷轴 · 每房排除1项"
	}
	rewards.shuffle()
	var choices = HBoxContainer.new()
	choices.add_theme_constant_override("separation", 7)
	content.add_child(choices)
	for i in range(3):
		var reward: String = rewards[i]
		add_button(descriptions[reward], select_reward.bind(reward), choices)

func select_reward(reward: String) -> void:
	if mode != "reward":
		return
	upgrades.append(reward)
	match reward:
		"首答星光": attack_color = Color("#ffda88")
		"练习星光": attack_color = Color("#b7e58b")
		"通关星光": attack_color = Color("#9ae3ef")
		"提示卷轴": attack_color = Color("#d6adfa")
	room += 1
	load_room()

func finish() -> void:
	mode = "end"
	clear_content()
	add_label("知识森林守护成功！", 21, Color("#ffda88"))
	add_label("完成 %d 题 · 首次答对 %d 题 · 收集 %d 颗星星" % [completed, first_try_correct, stars], 15)
	if errors.is_empty():
		add_label("本轮暂无需要复习的题目。", 14)
	else:
		add_button("复习 %d 道需要巩固的题目" % errors.size(), start_review)
	var actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 7)
	content.add_child(actions)
	add_button("继续" + GRADE_NAMES[selected_grade - 1] + "冒险", start_run, actions)
	add_button("更换年级", show_grade_menu, actions)
	overlay.show()

func start_review() -> void:
	review_index = 0
	show_review()

func show_review() -> void:
	if review_index >= errors.size():
		finish()
		return
	mode = "review"
	clear_content()
	var q = errors[review_index]
	add_label("复习 %d / %d · %s" % [review_index + 1, errors.size(), q["subject"]], 15, Color("#ffda88"))
	add_label(q["prompt"] + "  答案：" + q["options"][q["answer"]], 15)
	add_label(q["explain"], 14)
	add_button("下一条", next_review)

func next_review() -> void:
	review_index += 1
	show_review()
func draw_text_at(value: String, x: float, y: float, size: int = 13, color: Color = Color("#eff6e0")) -> void:
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#25394e"))
	draw_rect(Rect2(0, 54, 640, 124), Color("#324e5a"))
	draw_rect(Rect2(0, 110, 640, 68), Color("#41665e"))
	# Distant trees, fireflies and original pixel scenery.
	for i in range(11):
		var x = i * 64 - 18
		var h = 48 + (i * 37) % 43
		draw_rect(Rect2(x + 22, FLOOR_Y - h, 8, h), Color("#2f494b"))
		draw_rect(Rect2(x + 5, FLOOR_Y - h - 24, 44, 46), Color("#365658"))
		draw_rect(Rect2(x + 14, FLOOR_Y - h - 38, 28, 18), Color("#365658"))
	for i in range(16):
		var x = 20 + (i * 79) % 607
		var y = 63 + (i * 47) % 100
		draw_rect(Rect2(x, y + round(sin(time * 1.8 + i) * 2), 2, 2), Color("#c9dbaa"))
	draw_rect(Rect2(0, FLOOR_Y, 640, 16), Color("#463e46"))
	draw_rect(Rect2(0, FLOOR_Y, 640, 7), Color("#80a875"))
	for i in range(40):
		draw_rect(Rect2(i * 16, FLOOR_Y + 8, 7, 3), Color("#63575b"))
	for enemy in enemies:
		draw_enemy(enemy)
	for p in particles:
		draw_rect(Rect2(p["pos"], Vector2(3, 3)), p["color"])
	draw_player()
	if attack_timer > 0:
		var progress = clampf(1.0 - attack_timer / 0.42, 0, 1)
		var projectile = (pos - Vector2(0, 20)).lerp(attack_target, progress)
		draw_rect(Rect2(projectile - Vector2(10, 3), Vector2(20, 6)), attack_color)
		draw_rect(Rect2(projectile - Vector2(4, 7), Vector2(8, 14)), Color("#fff5ce"))
	draw_rect(Rect2(0, 0, 640, 54), Color("#1f2e3c"))
	draw_text_at("星芽冒险", 14, 20, 16, Color("#f9d488"))
	draw_text_at("%s · 关卡 %d / %d" % [ "请选择年级" if mode == "grade_menu" else GRADE_NAMES[selected_grade - 1], room, TOTAL_ROOMS], 14, 40, 12)
	draw_text_at("已完成 %d 题" % completed, 270, 20, 14)
	draw_text_at("知识星星 %d" % stars, 270, 40, 12, Color("#f9d488"))
	draw_text_at("选择正确答案释放攻击", 467, 21, 11)
	draw_text_at("没有答题时限", 501, 40, 10, Color("#b3c8bf"))

func draw_player() -> void:
	var origin = Vector2(round(pos.x) - 12, round(pos.y) - 33)
	for y in range(PLAYER_ART.size()):
		var line: String = PLAYER_ART[y]
		for x in range(line.length()):
			var symbol = line[x]
			if PLAYER_COLORS.has(symbol):
				var px = x if facing > 0 else line.length() - 1 - x
				draw_rect(Rect2(origin + Vector2(px * 3, y * 3), Vector2(3, 3)), PLAYER_COLORS[symbol])
	draw_rect(Rect2(pos.x + facing * 13 - 2, pos.y - 20, 4, 13), Color("#fdca77"))
	draw_rect(Rect2(pos.x + facing * 16 - 2, pos.y - 30, 4, 12), Color("#d8f2ed"))

func draw_enemy(enemy: Dictionary) -> void:
	var x: float = round(enemy["x"])
	var scale_px: float = 1.65 if enemy["boss"] else 1.0
	var tint = Color("#f8d9b0") if enemy["hit"] > 0 else (Color("#b58bce") if enemy["boss"] else Color("#8c83b8"))
	var y = FLOOR_Y - 25 * scale_px
	draw_rect(Rect2(x - 12 * scale_px, y + 6 * scale_px, 24 * scale_px, 19 * scale_px), tint)
	draw_rect(Rect2(x - 8 * scale_px, y, 16 * scale_px, 22 * scale_px), tint)
	draw_rect(Rect2(x - 10 * scale_px, y + 9 * scale_px, 5 * scale_px, 6 * scale_px), Color("#2b304a"))
	draw_rect(Rect2(x + 5 * scale_px, y + 9 * scale_px, 5 * scale_px, 6 * scale_px), Color("#2b304a"))
	if enemy["boss"]:
		draw_rect(Rect2(x - 13, y - 9, 8, 10), Color("#f5c46e"))
		draw_rect(Rect2(x + 5, y - 9, 8, 10), Color("#f5c46e"))
	draw_rect(Rect2(x - 13 * scale_px, y - 13, 26 * scale_px, 4), Color("#48394a"))
	draw_rect(Rect2(x - 13 * scale_px, y - 13, 26 * scale_px * float(enemy["hp"]) / float(enemy["max"]), 4), Color("#efb283"))
