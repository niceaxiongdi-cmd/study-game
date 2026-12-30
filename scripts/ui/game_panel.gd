extends CanvasLayer
const GradeSelect = preload("res://scripts/ui/grade_select.gd")
const QuestionPanel = preload("res://scripts/ui/question_panel.gd")
const FeedbackPanel = preload("res://scripts/ui/feedback_panel.gd")
const RewardSelect = preload("res://scripts/ui/reward_select.gd")
const ResultPanel = preload("res://scripts/ui/result_panel.gd")

signal intent(action: String, args: Array)
var font = SystemFont.new()
var overlay: PanelContainer
var content: VBoxContainer
var generation: int = 0

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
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
	add_child(overlay)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	overlay.add_child(content)

func render(v: Dictionary) -> void:
	generation += 1
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	overlay.size = Vector2(616, 155)
	match v["phase"]:
		"grade_menu": GradeSelect.render(self, v)
		"quiz": QuestionPanel.render(self, v)
		"feedback_correct", "feedback_wrong": FeedbackPanel.render(self, v)
		"reward": RewardSelect.render(self, v)
		"end", "review": ResultPanel.render(self, v)
		"error":
			add_label("无法继续冒险", 19, Color("#ffda88"))
			add_label(v["error"], 14)
			add_button("返回年级选择", "menu", [])
		"paused": add_label("已暂停", 19)

func row() -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	content.add_child(h)
	return h

func add_label(value: String, size: int, color: Color = Color("#eef2df")) -> void:
	var label = Label.new()
	label.text = value
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 580
	content.add_child(label)

func add_button(value: String, action: String, args: Array, parent: Container = null) -> void:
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
	button.pressed.connect(dispatch.bind(generation, action, args))
	(content if parent == null else parent).add_child(button)

func dispatch(version: int, action: String, args: Array) -> void:
	if version == generation:
		intent.emit(action, args)
