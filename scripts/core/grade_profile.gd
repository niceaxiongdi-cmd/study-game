extends RefCounted
const NAMES = ["一年级", "二年级", "三年级", "四年级", "五年级", "六年级"]
const SUBJECTS = ["zh", "math", "en"]
var grade: int = 1
var default_grade: int = 1
var overrides: Dictionary = {}
var adaptive = true
var sound_enabled = true
var reduced_motion = false

func select(value: int) -> bool:
	if value < 1 or value > NAMES.size():
		return false
	grade = value
	return true

func choose_default(value: int) -> bool:
	if not select(value):
		return false
	default_grade = value
	return true

func set_subject(subject: String, value: int) -> bool:
	if not subject in SUBJECTS or value < 0 or value > 6:
		return false
	if value == 0:
		overrides.erase(subject)
	else:
		overrides[subject] = value
	return true

func effective_grade(subject: String) -> int:
	return overrides.get(subject, default_grade)

func data() -> Dictionary:
	return {"grade": default_grade, "subject_grades": overrides.duplicate()}

func restore(d: Dictionary, settings: Dictionary) -> void:
	choose_default(1)
	var saved = d.get("grade", 1)
	if saved is int:
		choose_default(saved)
	overrides.clear()
	if d.get("subject_grades") is Dictionary:
		for key in SUBJECTS:
			var value = d.subject_grades.get(key, 0)
			if value is int:
				set_subject(key, value)
	adaptive = settings.get("adaptive", true) == true
	sound_enabled = settings.get("sound_enabled", true) == true
	reduced_motion = settings.get("reduced_motion", false) == true
