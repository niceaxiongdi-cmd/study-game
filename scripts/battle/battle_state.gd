extends RefCounted

var enemies: Array = []
var progress = 0

func setup(room: int, total_rooms: int, rng: RandomNumberGenerator) -> void:
	enemies.clear()
	progress = 0
	if room == total_rooms:
		enemies.append({"id": 0, "hp": 3, "max": 3, "boss": true})
	else:
		for i in range(rng.randi_range(2, 3)):
			enemies.append({"id": i, "hp": 1, "max": 1, "boss": false})

func attack() -> Dictionary:
	if enemies.is_empty():
		return {}
	var target = enemies[0]
	target["hp"] -= 1
	var hit = target.duplicate(true)
	if target["hp"] <= 0:
		enemies.remove_at(0)
	progress += 1
	return hit

func cleared() -> bool:
	return enemies.is_empty()
