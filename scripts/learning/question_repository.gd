extends RefCounted

const SUBJECTS = ["zh", "math", "en"]
const LABELS = {"zh": "语文", "math": "数学", "en": "英语"}
const VOCAB_TYPES = ["单词认读", "单词匹配", "颜色单词", "数字单词"]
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
	if q["subject"] != subject or q["grade"] != grade or q["type"] != "single_choice":
		return false
	if not q["difficulty"] in ["basic", "intermediate", "challenge"] or not q["status"] in ["draft", "reviewed", "published", "retired"]:
		return false
	if subject == "en" and grade <= 2 and not q["type_label"] in VOCAB_TYPES:
		return false
	# M1 supports text questions only: reject unimplemented media instead of silently ignoring it.
	if q["image_key"] != null or q["audio_key"] != null:
		return false
	if not q["options"] is Array or q["options"].size() != 3:
		return false
	var ids = {}
	var texts = {}
	for option in q["options"]:
		if not option is Dictionary or not option.get("id") is String or not option.get("text") is String:
			return false
		if option["id"].is_empty() or option["text"].strip_edges().is_empty() or ids.has(option["id"]) or texts.has(option["text"]):
			return false
		ids[option["id"]] = true
		texts[option["text"]] = true
	return ids.has(q["correct_option_id"])
