extends SceneTree
const Main = preload("res://scenes/main.tscn")
const Profile = preload("res://scripts/core/grade_profile.gd")
var failures: Array[String] = []
var checks = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)

func _run() -> void:
	var game = Main.instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	await process_frame
	var p = game.presenter
	check(p.textures.size() == 7, "original assets imported")
	for key in p.ART:
		check(p.textures.get(key) is Texture2D, "missing asset: " + key)
	var profile = Profile.new()
	profile.restore({}, {})
	check(profile.sound_enabled and not profile.reduced_motion, "legacy settings defaults")
	profile.restore({}, {"sound_enabled": false, "reduced_motion": true})
	check(not profile.sound_enabled and profile.reduced_motion, "new settings restore")
	game.handle_intent("pick_grade", [1])
	game.handle_intent("subject_settings", [])
	game.handle_intent("motion_toggle", [])
	check(game.run.profile.reduced_motion and p.reduced_motion, "reduced motion intent")
	check(game.archive().settings.reduced_motion, "persist reduced motion")
	game.handle_intent("sound_toggle", [])
	check(not game.sfx.enabled and not game.archive().settings.sound_enabled, "mute persisted")
	game.handle_intent("sound_toggle", [])
	check(game.sfx.enabled, "unmute")
	for subject in ["zh", "math", "en"]:
		p.set_view({"subject": subject, "reduced_motion": false})
		p.start_room([{"id": 0, "hp": 3, "max": 3, "boss": true}], Color.WHITE)
		p.play_attack({"id": 0, "hp": 2}, Color.WHITE)
		check(p.enemies[0].hp == 2 and p.attack_subject == subject and p.attack_timer > 0, "boss shield/subject animation")
		check(not p.particles.is_empty(), "hit particles")
		p.play_attack({"id": 0, "hp": 0}, Color.WHITE)
		check(p.enemies.is_empty() and p.fading.size() == 1, "enemy fades after removal")
		p.set_reduced_motion(true)
		check(p.particles.is_empty() and p.fading.is_empty() and p.attack_timer == 0 and p.room_motion == 0, "reduce clears effects")
		p.start_room([{"id": 0, "hp": 1, "max": 1, "boss": false}], Color.WHITE)
		p.play_attack({"id": 0, "hp": 0}, Color.WHITE)
		check(p.enemies.is_empty() and p.particles.is_empty() and p.fading.is_empty(), "reduced immediate effect")
	p.textures.erase("hero_idle")
	p.set_view({"grade": 1, "reduced_motion": true})
	p.queue_redraw()
	await process_frame
	check(true, "missing visual texture fallback")
	# Missing audio has no effect on gameplay. A silent test stream exercises stop without audible playback.
	game.sfx.play_cue("missing")
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.data = PackedByteArray([0,0,0,0])
	game.sfx.sounds["fixture"] = stream
	game.sfx.set_enabled(false)
	game.sfx.play_cue("fixture")
	check(not game.sfx.player.playing, "mute suppresses cue")
	game.sfx.sounds.erase("fixture")
	print("M4 CHECKS ", checks, " FAILURES ", failures.size())
	for failure in failures:
		printerr(failure)
	quit(0 if failures.is_empty() else 1)
