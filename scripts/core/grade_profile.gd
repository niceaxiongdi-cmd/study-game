extends RefCounted

const NAMES = ["一年级", "二年级", "三年级", "四年级", "五年级", "六年级"]
var grade: int = 1

func select(value: int) -> bool:
	if value < 1 or value > NAMES.size():
		return false
	grade = value
	return true

func effective_grade(_subject: String) -> int:
	return grade
