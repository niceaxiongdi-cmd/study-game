extends Node2D
const Profile = preload("res://scripts/core/grade_profile.gd")
const FLOOR_Y = 178.0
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

var visual_rng = RandomNumberGenerator.new()
var font = SystemFont.new()
var view: Dictionary = {}
var pos = Vector2(150, FLOOR_Y)
var facing = 1
var attack_timer = 0.0
var attack_target = Vector2.ZERO
var attack_color = Color("#ffda88")
var time = 0.0
var enemies: Array = []
var particles: Array = []

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	visual_rng.seed = 7

func set_view(value: Dictionary) -> void:
	view = value

func start_room(new_enemies: Array, color: Color) -> void:
	enemies = new_enemies.duplicate(true)
	particles.clear()
	attack_timer = 0.0
	attack_color = color
	for i in range(enemies.size()):
		enemies[i]["x"] = 440.0 if enemies[i]["boss"] else 355.0 + i * 82.0
		enemies[i]["hit"] = 0.0

func play_attack(hit: Dictionary, color: Color) -> void:
	if hit.is_empty():
		return
	attack_color = color
	for i in range(enemies.size()):
		var enemy = enemies[i]
		if enemy["id"] == hit["id"]:
			attack_target = Vector2(enemy["x"], FLOOR_Y - 19)
			attack_timer = 0.42
			enemy["hp"] = hit["hp"]
			enemy["hit"] = 0.42
			burst(attack_target, attack_color)
			if enemy["hp"] <= 0:
				enemies.remove_at(i)
			break

func _physics_process(delta: float) -> void:
	time += delta
	attack_timer = maxf(0, attack_timer - delta)
	for enemy in enemies:
		enemy["hit"] = maxf(0, enemy["hit"] - delta)
		enemy["x"] = move_toward(enemy["x"], 340.0 if enemy["boss"] else 305.0 + enemies.find(enemy) * 72.0, 12.0 * delta)
	for p in particles:
		p["life"] -= delta
		p["pos"] += p["vel"] * delta
		p["vel"] += Vector2(0, 120) * delta
	particles = particles.filter(func(p): return p["life"] > 0)
	queue_redraw()

func burst(at: Vector2, color: Color) -> void:
	for i in range(9):
		particles.append({"pos": at, "vel": Vector2(visual_rng.randf_range(-65, 65), visual_rng.randf_range(-100, -20)), "life": visual_rng.randf_range(0.2, 0.45), "color": color})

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
	draw_text_at("%s · 关卡 %d / %d" % [ "请选择年级" if view.get("phase", "grade_menu") == "grade_menu" else Profile.NAMES[view.get("grade", 1) - 1], view.get("room", 0), 5], 14, 40, 12)
	draw_text_at("已完成 %d 题" % view.get("completed", 0), 270, 20, 14)
	draw_text_at("知识星星 %d" % view.get("stars", 0), 270, 40, 12, Color("#f9d488"))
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
