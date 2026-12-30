extends RefCounted
const Random = preload("res://scripts/core/run_random.gd")
const LABELS = {"first_star": "首答星光 · 首答+1星", "practice_star": "练习星光 · 每2题+1星", "clear_star": "通关星光 · 清房+3星", "hint_scroll": "提示卷轴 · 每房排除1项"}
const COLORS = {"first_star": "#ffda88", "practice_star": "#b7e58b", "clear_star": "#9ae3ef", "hint_scroll": "#d6adfa"}
var offer: Array = []
var offer_id = 0
var consumed = true
var hints_left = 0

func start_room(upgrades: Array) -> void:
	hints_left = upgrades.count("hint_scroll")
	consumed = true
	offer.clear()

func create_offer(rng: RandomNumberGenerator) -> void:
	offer_id += 1
	offer = Random.shuffle(LABELS.keys(), rng).slice(0, 3)
	consumed = false

func choose(id: int, reward: String, upgrades: Array) -> bool:
	if id != offer_id or consumed or not offer.has(reward):
		return false
	consumed = true
	upgrades.append(reward)
	return true

func stars_for_answer(upgrades: Array, completed: int, first_try: bool, clear: bool) -> int:
	var stars = 1
	if first_try:
		stars += upgrades.count("first_star")
	if completed % 2 == 0:
		stars += upgrades.count("practice_star")
	if clear:
		stars += 3 * upgrades.count("clear_star")
	return stars
