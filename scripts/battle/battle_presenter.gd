extends Node2D
const Repo = preload("res://scripts/learning/question_repository.gd")
const Profile = preload("res://scripts/core/grade_profile.gd")
const FLOOR_Y = 178.0
const COLORS = {"zh": Color("#f7ce82"), "math": Color("#8ee3d7"), "en": Color("#c8b8ff")}
const ART = ["forest", "hero_idle", "hero_step", "hero_attack", "mossling", "dewling", "boss"]
var textures: Dictionary = {}
var visual_rng = RandomNumberGenerator.new()
var font = SystemFont.new()
var view: Dictionary = {}
var pos = Vector2(150, FLOOR_Y)
var attack_timer = 0.0
var attack_target = Vector2.ZERO
var attack_color = Color("#ffda88")
var time = 0.0
var room_motion = 0.0
var enemies: Array = []
var particles: Array = []
var fading: Array = []
var reduced_motion = false
var attack_subject = "zh"

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Arial"])
	visual_rng.seed = 7
	for key in ART:
		var path = "res://data/art/" + key + ".png"
		if ResourceLoader.exists(path):
			textures[key] = load(path)

func set_view(value: Dictionary) -> void:
	view = value
	set_reduced_motion(value.get("reduced_motion", false))
	queue_redraw()

func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if value:
		particles.clear()
		fading.clear()
		attack_timer = 0.0
		room_motion = 0.0

func start_room(new_enemies: Array, color: Color) -> void:
	enemies = new_enemies.duplicate(true)
	particles.clear()
	fading.clear()
	attack_timer = 0.0
	attack_color = color
	room_motion = 0.0 if reduced_motion or new_enemies.is_empty() else 0.45
	for i in range(enemies.size()):
		enemies[i]["x"] = 440.0 if enemies[i]["boss"] else 355.0 + i * 82.0
		enemies[i]["hit"] = 0.0

func play_attack(hit: Dictionary, color: Color) -> void:
	if hit.is_empty():
		return
	attack_subject = view.get("subject", "zh")
	attack_color = COLORS.get(attack_subject, color)
	for i in range(enemies.size()):
		var enemy = enemies[i]
		if enemy["id"] == hit["id"]:
			attack_target = Vector2(enemy["x"], FLOOR_Y - (36 if enemy.boss else 20))
			attack_timer = 0.0 if reduced_motion else 0.46
			enemy["hp"] = hit["hp"]
			enemy["hit"] = 0.0 if reduced_motion else 0.46
			if not reduced_motion:
				burst(attack_target, attack_color)
			if enemy["hp"] <= 0:
				if not reduced_motion:
					fading.append({"enemy": enemy.duplicate(true), "life": 0.42})
				enemies.remove_at(i)
			break
	queue_redraw()

func _physics_process(delta: float) -> void:
	if reduced_motion or view.get("phase") == "paused":
		return
	time += delta
	room_motion = maxf(0, room_motion - delta)
	attack_timer = maxf(0, attack_timer - delta)
	for enemy in enemies:
		enemy["hit"] = maxf(0, enemy["hit"] - delta)
		enemy["x"] = move_toward(enemy["x"], 365.0 if enemy["boss"] else 330.0 + enemies.find(enemy) * 72.0, 16.0 * delta)
	for p in particles:
		p["life"] -= delta
		p["pos"] += p["vel"] * delta
		p["vel"] += Vector2(0, 100) * delta
	particles = particles.filter(func(p): return p["life"] > 0)
	for ghost in fading:
		ghost.life -= delta
	fading = fading.filter(func(g): return g.life > 0)
	queue_redraw()

func burst(at: Vector2, color: Color) -> void:
	for i in range(10):
		particles.append({"pos": at, "vel": Vector2(visual_rng.randf_range(-65, 65), visual_rng.randf_range(-85, -15)), "life": visual_rng.randf_range(0.18, 0.42), "color": color})

func sprite(key: String, bottom: Vector2, scale_px: float, tint: Color = Color.WHITE) -> void:
	if textures.has(key) and textures[key] != null:
		var tex: Texture2D = textures[key]
		var size = tex.get_size() * scale_px
		draw_texture_rect(tex, Rect2(bottom - Vector2(size.x / 2, size.y), size), false, tint)
	else:
		draw_rect(Rect2(bottom - Vector2(10, 24), Vector2(20, 24)), Color("#8bbcb0") * tint)

func draw_text_at(value: String, x: float, y: float, size: int = 13, color: Color = Color("#eff6e0")) -> void:
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#203446"))
	if textures.has("forest") and textures.forest != null:
		draw_texture_rect(textures.forest, Rect2(0, 54, 640, 140), false)
	else:
		draw_rect(Rect2(0, 54, 640, 124), Color("#426b66"))
		draw_rect(Rect2(0, 178, 640, 16), Color("#80a875"))
	for i in range(15):
		var x = 20 + (i * 79) % 607
		var y = 65 + (i * 47) % 90
		draw_rect(Rect2(x, y + (0.0 if reduced_motion else round(sin(time * 1.7 + i) * 2)), 2, 2), Color("#c3d49b"))
	for enemy in enemies:
		draw_enemy(enemy)
	for ghost in fading:
		draw_enemy(ghost.enemy, Color(1, 1, 1, clampf(ghost.life / 0.42, 0, 1)), false)
	for p in particles:
		draw_rect(Rect2(p["pos"], Vector2(3, 3)), p["color"])
	var offset = round(room_motion * -42.0)
	var windup = 0.0 if reduced_motion else round(8 * sin(PI * attack_timer / 0.46))
	var hero = "hero_attack" if attack_timer > 0 else ("hero_step" if not reduced_motion and (room_motion > 0 or int(time * 2.0) % 2 == 1) else "hero_idle")
	sprite(hero, pos + Vector2(offset + windup, 0), 2.0)
	if attack_timer > 0:
		var progress = clampf(1.0 - attack_timer / 0.46, 0, 1)
		var projectile = (pos - Vector2(0, 28)).lerp(attack_target, progress)
		draw_rect(Rect2(projectile - Vector2(10, 3), Vector2(20, 6)), attack_color)
		if attack_subject == "math":
			draw_rect(Rect2(projectile - Vector2(4, 6), Vector2(8, 12)), Color("#d7fff1"))
		elif attack_subject == "en":
			draw_rect(Rect2(projectile - Vector2(3, 8), Vector2(6, 16)), Color("#f5edff"))
			draw_rect(Rect2(projectile - Vector2(8, 3), Vector2(16, 6)), Color("#f5edff"))
		else:
			draw_rect(Rect2(projectile - Vector2(7, 5), Vector2(14, 10)), Color("#fff1be"))
			draw_rect(Rect2(projectile - Vector2(1, 5), Vector2(2, 10)), Color("#b78a62"))
	draw_rect(Rect2(0, 0, 640, 54), Color("#1c2e3c"))
	draw_rect(Rect2(0, 52, 640, 2), Color("#5a857f"))
	draw_text_at("星芽冒险", 14, 20, 16, Color("#f9d488"))
	draw_text_at(("%s · 第%d关 / 5" % [Profile.NAMES[view.get("grade", 1) - 1], view.get("room", 0)]) if view.get("room", 0) > 0 else "选年级" if view.get("phase", "grade_menu") == "grade_menu" else Profile.NAMES[view.get("grade", 1) - 1], 14, 40, 12)
	draw_text_at("做完 %d 题" % view.get("completed", 0), 270, 20, 14)
	draw_text_at("星星 %d" % view.get("stars", 0), 270, 40, 12, Color("#f9d488"))
	if view.get("room", 0) > 0:
		draw_text_at(Repo.LABELS.get(view.get("subject", ""), ""), 420, 20, 13)
		draw_text_at("慢慢答，不限时", 417, 40, 10, Color("#b3c8bf"))

func draw_enemy(enemy: Dictionary, fade: Color = Color.WHITE, show_health: bool = true) -> void:
	var x: float = round(enemy["x"])
	var boss: bool = enemy["boss"]
	var scale_px = 1.8 if boss else 1.65
	var tint = Color("#fff1cf") if enemy["hit"] > 0 else Color.WHITE
	var bob = 0.0 if reduced_motion else round(sin(time * 3.0 + enemy.id) * 1.5)
	var key = "boss" if boss else ("mossling" if int(enemy.id) % 2 == 0 else "dewling")
	sprite(key, Vector2(x, FLOOR_Y + bob), scale_px, tint * fade)
	if not show_health:
		return
	var y = FLOOR_Y - (87 if boss else 45)
	var width = 54.0 if boss else 33.0
	draw_rect(Rect2(x - width / 2, y, width, 4), Color("#3f4052"))
	draw_rect(Rect2(x - width / 2, y, width * float(enemy.hp) / float(enemy.max), 4), Color("#efb283"))
	if boss:
		for i in range(int(enemy.max)):
			var c = Color("#bfe6dc") if i < int(enemy.hp) else Color("#6c6678")
			draw_rect(Rect2(x - 18 + i * 13, y + 7, 10, 4), c)
