extends RefCounted
# Entry answers are matched locally; never evaluate an input as code.
const ENTRY_TYPES = ["text_entry", "number_entry"]
const MAX_LENGTH = 40

static func is_entry(q: Dictionary) -> bool:
	return q.get("type") in ENTRY_TYPES

static func fold_width(value: String) -> String:
	var out = ""
	for i in range(value.length()):
		var c = value.unicode_at(i)
		if c >= 0xff01 and c <= 0xff5e:
			c -= 0xfee0
		elif c == 0x3000:
			c = 32
		elif c == 0x2212:
			c = 45
		out += String.chr(c)
	return out

static func digits(value: String) -> bool:
	if value.is_empty():
		return false
	for i in range(value.length()):
		var c = value.unicode_at(i)
		if c < 48 or c > 57:
			return false
	return true

static func number_key(value: String) -> String:
	var n = value.strip_edges()
	var negative = n.begins_with("-")
	if negative or n.begins_with("+"):
		n = n.substr(1)
	var parts = n.split(".")
	if parts.size() > 2:
		return ""
	var whole = parts[0]
	var fraction = parts[1] if parts.size() == 2 else ""
	if (whole.is_empty() and fraction.is_empty()) or (not whole.is_empty() and not digits(whole)) or (not fraction.is_empty() and not digits(fraction)):
		return ""
	if whole.is_empty():
		whole = "0"
	while whole.length() > 1 and whole.begins_with("0"):
		whole = whole.substr(1)
	while fraction.ends_with("0"):
		fraction = fraction.left(fraction.length() - 1)
	var sign_text = "-" if negative and (whole != "0" or not fraction.is_empty()) else ""
	return sign_text + whole + ("." + fraction if not fraction.is_empty() else "")

static func key(q: Dictionary, raw: String) -> String:
	if raw.length() > MAX_LENGTH:
		return ""
	var normalized = fold_width(raw).strip_edges()
	if normalized.is_empty():
		return ""
	if q.get("type") == "number_entry":
		return number_key(normalized)
	if q.get("subject") == "en":
		normalized = normalized.to_lower()
		var words = normalized.split(" ", false)
		normalized = " ".join(words)
	return normalized

static func valid_entry(q: Dictionary, raw: String) -> bool:
	return is_entry(q) and not key(q, raw).is_empty()

static func matches(q: Dictionary, raw: String) -> bool:
	var answer = key(q, raw)
	if not is_entry(q) or answer.is_empty():
		return false
	for accepted in q.get("accepted_answers", []):
		if accepted is String and key(q, accepted) == answer:
			return true
	return false

static func solution(q: Dictionary) -> String:
	if is_entry(q):
		var allowed = q.get("accepted_answers", [])
		return allowed[0] if not allowed.is_empty() else ""
	for o in q.get("options", []):
		if o.id == q.get("correct_option_id"):
			return o.text
	return ""

static func test_value(q: Dictionary, correct: bool = true) -> String:
	if is_entry(q):
		return solution(q) if correct else ("999999" if q.type == "number_entry" else "不正确")
	if correct:
		return q.correct_option_id
	for option in q.options:
		if option.id != q.correct_option_id:
			return option.id
	return ""
