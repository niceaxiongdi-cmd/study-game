extends RefCounted

const ALLOWED = {
	"grade_menu": ["room_enter", "error"],
	"subject_menu": ["room_enter", "error", "grade_menu"],
	"room_enter": ["quiz", "error"],
	"quiz": ["feedback_correct", "feedback_wrong", "error"],
	"feedback_wrong": ["quiz"],
	"feedback_correct": ["quiz", "reward", "end", "error"],
	"reward": ["room_enter"],
	"end": ["review", "grade_menu", "room_enter"],
	"review": ["end"],
	"error": ["grade_menu"]
}
var phase = "grade_menu"
var room = 0
var completed = 0
var first_try_correct = 0
var independent_correct = 0
var stars = 0
var errors: Array = []
var upgrades: Array = []
var review_index = 0
var suspended_phase = ""

func transition(next: String) -> bool:
	if not next in ALLOWED.get(phase, []):
		return false
	phase = next
	return true

func reset_progress() -> void:
	room = 1
	completed = 0
	first_try_correct = 0
	independent_correct = 0
	stars = 0
	errors.clear()
	upgrades.clear()
	review_index = 0

# In-memory transition support; actual checkpoint persistence is M2.
func suspend() -> bool:
	if not phase in ["quiz", "feedback_correct", "feedback_wrong", "reward"]:
		return false
	suspended_phase = phase
	phase = "paused"
	return true

func resume() -> bool:
	if phase != "paused" or suspended_phase.is_empty():
		return false
	phase = suspended_phase
	suspended_phase = ""
	return true
