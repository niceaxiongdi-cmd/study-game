extends RefCounted

const Rules = preload("res://scripts/learning/answer_rules.gd")
const SUBJECTS = ["zh", "math", "en"]
const LABELS = {"zh": "语文", "math": "数学", "en": "英语"}
const VOCAB_TYPES = ["单词认读", "单词匹配", "颜色单词", "数字单词"]
const TYPES = ["single_choice", "image_choice", "word_fill", "number_fill", "text_entry", "number_entry"]
const REQUIRED = ["id", "subject", "grade", "knowledge_id", "type", "type_label", "difficulty", "curriculum", "prompt", "options", "correct_option_id", "explanation", "image_key", "audio_key", "status"]
var pools: Dictionary = {}
var errors: Array[String] = []

func load_bank(allow_draft: bool = false) -> bool:
	pools.clear()
	errors.clear()
	var ids = {}
	for subject in SUBJECTS:
		for grade in range(1, 7):
			var path = "res://data/questions/%s/grade_%02d.json" % [subject, grade]
			if not FileAccess.file_exists(path):
				errors.append("Missing bank: " + path)
				continue
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not parsed is Dictionary or parsed.get("schema_version") != 1 or not parsed.get("questions") is Array:
				errors.append("Invalid bank: " + path)
				continue
			var pool: Array = []
			for q in parsed["questions"]:
				if not validate(q, subject, grade) or ids.has(q.get("id", "")):
					errors.append("Invalid/duplicate item: " + path)
					continue
				ids[q["id"]] = true
				if q["status"] == "published" or (allow_draft and q["status"] == "draft"):
					pool.append(q)
			pools[key(subject, grade)] = pool
	if not errors.is_empty():
		pools.clear()
		return false
	return true

func key(subject: String, grade: int) -> String:
	return "%s:%d" % [subject, grade]

func query(subject: String, grade: int) -> Array:
	return pools.get(key(subject, grade), []).duplicate(true)

func validate(q, subject: String, grade: int) -> bool:
	if not q is Dictionary:
		return false
	for field in REQUIRED:
		if not q.has(field):
			return false
	for field in ["id", "knowledge_id", "type_label", "curriculum", "prompt", "explanation"]:
		if not q[field] is String or q[field].strip_edges().is_empty():
			return false
	if q["subject"] != subject or q["grade"] != grade or not q["type"] in TYPES:
		return false
	if not q["difficulty"] in ["basic", "intermediate", "challenge"] or not q["status"] in ["draft", "reviewed", "published", "retired"]:
		return false
	if q.status == "published":
		var review = q.get("review")
		if q.curriculum == "unassigned" or not review is Dictionary or not review.get("reviewer_role") is String or review.reviewer_role.strip_edges().is_empty() or not review.get("date") is String or review.date.strip_edges().is_empty():
			return false
	if subject == "en" and grade <= 2 and not q["type_label"] in VOCAB_TYPES:
		return false
	# Only allow known local image resource identifiers; no paths, remote media or audio.
	if q["audio_key"] != null or (q.image_key != null and not valid_image(q.image_key)):
		return false
	if q["type"] != "image_choice" and q.image_key != null:
		return false
	if q["type"] in ["word_fill", "number_fill"] and not "___" in q.prompt:
		return false
	if Rules.is_entry(q):
		if (q.type == "number_entry") != (subject == "math") or not q.options is Array or not q.options.is_empty() or q.correct_option_id != "" or not q.get("accepted_answers") is Array or q.accepted_answers.is_empty() or not q.get("hint_text") is String or q.hint_text.strip_edges().is_empty():
			return false
		var answer_keys = {}
		for value in q.accepted_answers:
			if not value is String or not Rules.valid_entry(q, value):
				return false
			var normalized = Rules.key(q, value)
			if answer_keys.has(normalized):
				return false
			answer_keys[normalized] = true
		return true
	if not q["options"] is Array or q["options"].size() != 3:
		return false
	var ids = {}
	var texts = {}
	var images = {}
	for option in q["options"]:
		if not option is Dictionary or not option.get("id") is String or not option.get("text") is String:
			return false
		if option["id"].is_empty() or option["text"].strip_edges().is_empty() or ids.has(option["id"]) or texts.has(option["text"]):
			return false
		if option.get("image_key") != null:
			if not valid_image(option.image_key) or images.has(option.image_key):
				return false
			images[option.image_key] = true
		ids[option["id"]] = true
		texts[option["text"]] = true
	if q.type == "image_choice":
		if not ((q.image_key != null and images.is_empty()) or (q.image_key == null and images.size() == 3)):
			return false
	elif not images.is_empty():
		return false
	return ids.has(q["correct_option_id"])

static func valid_image(value) -> bool:
	return value is String and value.is_valid_identifier() and ResourceLoader.exists(image_path(value), "Texture2D")

static func image_path(key: String) -> String:
	return "res://data/study_icons/" + key + ".png"
