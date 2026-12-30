extends RefCounted
# One local record per question instance; attempts and hints are separate events.
var records: Dictionary = {}
var progress: Dictionary = {}

func record(run_id: String, q: Dictionary, instance: int, attempt: int, kind: String, correct: bool = false, independent: bool = false) -> void:
	var key = "%s:%d" % [run_id, instance]
	var rec: Dictionary = records.get(key, {"question_id": q.id, "grade": q.grade, "subject": q.subject, "knowledge_id": q.knowledge_id, "events": {}, "wrong": false, "hinted": false, "completed": false, "first_try": false, "independent": false})
	var event_id = "%s:%d" % [kind, attempt]
	if rec.events.has(event_id) or rec.completed:
		return
	rec.events[event_id] = {"kind": kind, "correct": correct}
	var p: Dictionary = progress.get(q.id, {"grade": q.grade, "subject": q.subject, "knowledge_id": q.knowledge_id, "completed": 0, "first_try": 0, "independent": 0, "wrong": 0, "hints": 0, "needs_review": false, "reviews": 0})
	if not rec.has("revisit"):
		rec.revisit = (p.needs_review or p.get("followup", false)) and p.get("last_run", "") != run_id
	p.last_run = run_id
	if kind == "hint":
		rec.hinted = true
		p.hints += 1
	elif correct:
		rec.completed = true
		rec.first_try = not rec.wrong
		rec.independent = independent
		p.completed += 1
		p.first_try += int(rec.first_try)
		p.independent += int(independent)
		if independent:
			p.needs_review = false
			p.followup = false
	else:
		rec.wrong = true
		p.wrong += 1
		p.needs_review = true
	records[key] = rec
	progress[q.id] = p

func review(q: Dictionary, correct: bool) -> void:
	if not progress.has(q.id):
		return
	var p: Dictionary = progress[q.id]
	p.reviews += 1
	p.needs_review = not correct
	p.followup = correct

func data() -> Dictionary:
	return {"records": records.duplicate(true), "progress": progress.duplicate(true)}

func restore(d: Dictionary) -> void:
	records = d.get("records", {}).duplicate(true)
	progress = d.get("progress", {}).duplicate(true)

func summary(run_id: String) -> Dictionary:
	var s = {"hinted": 0, "corrected": 0, "independent": 0, "completed": 0, "subjects": {"zh": [0, 0], "math": [0, 0], "en": [0, 0]}}
	for key in records:
		if not key.begins_with(run_id + ":"):
			continue
		var r: Dictionary = records[key]
		if r.completed:
			s.completed += 1
			s.hinted += int(r.hinted)
			s.corrected += int(r.wrong)
			s.independent += int(r.independent)
			s.subjects[r.subject][0] += int(r.independent)
			s.subjects[r.subject][1] += 1
	return s

func pending(grade: int, subject: String = "", knowledge: String = "") -> Array:
	var ids = []
	for id in progress:
		var p: Dictionary = progress[id]
		if p.needs_review and p.grade == grade and (subject == "" or p.subject == subject) and (knowledge == "" or p.knowledge_id == knowledge):
			ids.append(id)
	return ids

func totals(grade: int, subject: String) -> Dictionary:
	var t = {"completed": 0, "independent": 0, "pending": 0, "hints": 0, "wrong": 0}
	for id in progress:
		var p: Dictionary = progress[id]
		if p.grade == grade and p.subject == subject:
			t.completed += p.completed
			t.independent += p.independent
			t.pending += int(p.needs_review)
			t.hints += p.hints
			t.wrong += p.wrong
	return t

# Deferred to another run, not imposed by a calendar or streak.
func due(grade: int, subject: String, run_id: String) -> Array:
	var ids = []
	for id in progress:
		var p = progress[id]
		if p.grade == grade and p.subject == subject and p.get("last_run", "") != run_id and (p.needs_review or p.get("followup", false)):
			ids.append(id)
	return ids

func was_revisit(run_id: String, instance: int) -> bool:
	return records.get("%s:%d" % [run_id, instance], {}).get("revisit", false)
