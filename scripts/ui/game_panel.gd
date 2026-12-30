extends CanvasLayer
const Rules = preload("res://scripts/learning/answer_rules.gd")
const GradeSelect = preload("res://scripts/ui/grade_select.gd")
const QuestionPanel = preload("res://scripts/ui/question_panel.gd")
const FeedbackPanel = preload("res://scripts/ui/feedback_panel.gd")
const RewardSelect = preload("res://scripts/ui/reward_select.gd")
const BookPanel = preload("res://scripts/ui/book_panel.gd")
const Repository = preload("res://scripts/learning/question_repository.gd")
const ResultPanel = preload("res://scripts/ui/result_panel.gd")

signal intent(action: String, args: Array)
var font = SystemFont.new()
var overlay: PanelContainer
var content: VBoxContainer
var generation: int = 0
var top: HBoxContainer
var status: Label

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	overlay = PanelContainer.new()
	overlay.position = Vector2(12, 197)
	overlay.size = Vector2(616, 155)
	var style = StyleBoxFlat.new()
	style.bg_color = Color("#1c3041")
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.border_color = Color("#f1c66b")
	style.set_border_width_all(2)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	overlay.add_theme_stylebox_override("panel", style)
	add_child(overlay)
	top = HBoxContainer.new()
	top.position = Vector2(510, 5)
	top.size = Vector2(118, 40)
	add_child(top)
	status = Label.new()
	status.position = Vector2(12, 57)
	status.add_theme_font_override("font", font)
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color("#ffda88"))
	add_child(status)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	overlay.add_child(content)

func render(v: Dictionary) -> void:
	generation += 1
	for child in top.get_children():
		top.remove_child(child)
		child.queue_free()
	status.text = v.get("notice", "")
	if v.get("exit_failed", false):
		add_button("不保存退出", "exit_unsaved", [], top)
	elif v["phase"] in ["quiz", "feedback_correct", "feedback_wrong", "reward"]:
		add_button("休息一下", "pause", [], top)
	elif v["phase"] == "grade_menu":
		add_button("清除记录", "clear", [], top)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	overlay.size = Vector2(616, 155)
	match v["phase"]:
		"grade_menu", "subject_menu", "book_subject", "history_subject", "subject_settings", "subject_grade": GradeSelect.render(self, v)
		"history": ResultPanel.history(self, v)
		"quiz": QuestionPanel.render(self, v)
		"feedback_correct", "feedback_wrong": FeedbackPanel.render(self, v)
		"reward": RewardSelect.render(self, v)
		"end", "review": ResultPanel.render(self, v)
		"error":
			add_label("无法继续冒险", 19, Color("#ffda88"))
			add_label(v["error"], 14)
			add_button("返回年级选择", "menu", [])
		"book_question", "book_feedback", "book_empty": BookPanel.render(self, v)
		"paused":
			add_label("休息一下吧！", 21, Color("#ffda88"))
			add_label("还可以接着玩，不用重来。", 15)
			var r = row()
			add_button("接着玩", "resume", [], r)
			add_button("保存并返回主页", "save_home", [], r)
		"clear_confirm":
			add_label("清除所有学习记录？", 19, Color("#ffda88"))
			add_label("错题和学习记录都会删除，不能找回。", 14)
			var r = row()
			add_button("不删", "cancel_clear", [], r)
			add_button("确定清除", "confirm_clear", [], r)

func row() -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	content.add_child(h)
	return h

func add_label(value: String, size: int, color: Color = Color("#eef2df"), parent: Container = null) -> void:
	var label = Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if parent == null:
		label.custom_minimum_size.x = 580
		content.add_child(label)
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(label)

func add_button(value: String, action: String, args: Array, parent: Container = null, height: int = 37) -> Button:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 15)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color("#365c69")
	normal.set_corner_radius_all(5)
	normal.set_border_width_all(1)
	normal.border_color = Color("#77908d")
	var hover = normal.duplicate()
	hover.bg_color = Color("#537a79")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	var pressed = normal.duplicate()
	pressed.bg_color = Color("#264654")
	var focused = normal.duplicate()
	focused.bg_color = Color(0, 0, 0, 0)
	focused.border_color = Color("#f9d488")
	focused.set_border_width_all(2)
	var disabled = normal.duplicate()
	disabled.bg_color = Color("#263d4b")
	disabled.border_color = Color("#536c72")
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focused)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", Color("#f1f5e7"))
	button.add_theme_color_override("font_disabled_color", Color("#adc0bf"))
	if not action.is_empty():
		button.pressed.connect(dispatch.bind(generation, action, args))
	(content if parent == null else parent).add_child(button)
	return button

func dispatch(version: int, action: String, args: Array) -> void:
	if version == generation:
		intent.emit(action, args)

func add_picture(key: String, parent: Container, height: int = 44) -> void:
	var picture = TextureRect.new()
	var path = Repository.image_path(key)
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size = Vector2(height, height)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(picture)

func add_prompt(question: Dictionary, size: int = 17) -> void:
	if question.get("image_key") != null:
		var h = row()
		add_picture(question.image_key, h, 44)
		add_label(question.prompt, size, Color("#eef2df"), h)
	else:
		add_label(question.prompt, size)

func add_choice(option: Dictionary, action: String, args: Array, parent: Container, height: int = 34) -> Button:
	var image_key = option.get("image_key")
	var b = add_button("" if image_key != null else option.text, action, args, parent, 56 if image_key != null else height)
	b.set_meta("option_text", option.text)
	b.set_meta("option_id", option.id)
	if image_key != null:
		var path = Repository.image_path(image_key)
		if ResourceLoader.exists(path):
			b.icon = load(path)
		else:
			b.text = option.text
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.add_theme_constant_override("icon_max_width", 48)
	return b

func add_answer_visual(q: Dictionary, text: String, size: int = 15) -> void:
	var key = q.get("image_key")
	if key == null:
		for o in q.options:
			if o.id == q.correct_option_id:
				key = o.get("image_key")
				break
	if key == null:
		add_label(text, size)
	else:
		var h = row()
		add_picture(key, h, 42)
		add_label(text, size, Color("#eef2df"), h)

func add_entry(q: Dictionary, action: String, args: Array) -> LineEdit:
	var h = row()
	var field = LineEdit.new()
	field.max_length = Rules.MAX_LENGTH
	field.placeholder_text = "在这里填数字" if q.type == "number_entry" else ("在这里写英文" if q.subject == "en" else "在这里写汉字")
	field.custom_minimum_size = Vector2(310, 38)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_override("font", font)
	field.add_theme_font_size_override("font_size", 19)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color("#31485b")
	normal.border_color = Color("#b5dedb")
	normal.set_border_width_all(1)
	normal.content_margin_left = 12
	field.add_theme_stylebox_override("normal", normal)
	var focus = normal.duplicate()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = Color("#f9d488")
	focus.set_border_width_all(2)
	field.add_theme_stylebox_override("focus", focus)
	h.add_child(field)
	var submit_button = add_button("提交答案", "", [], h, 38)
	submit_button.disabled = true
	var version = generation
	var send = func(raw):
		if Rules.valid_entry(q, raw):
			dispatch(version, action, args + [raw])
	field.text_changed.connect(func(value): submit_button.disabled = not Rules.valid_entry(q, value))
	field.text_submitted.connect(send)
	submit_button.pressed.connect(func(): send.call(field.text))
	if field.is_inside_tree():
		field.grab_focus()
	return field
