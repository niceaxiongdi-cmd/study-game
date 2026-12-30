extends Node
# Only short cues, not a soundtrack. Optional assets fail silently.
var enabled = true
var player = AudioStreamPlayer.new()
var sounds: Dictionary = {}

func _ready() -> void:
	add_child(player)
	player.volume_db = -13.0
	for key in ["correct", "retry"]:
		var path = "res://data/audio/" + key + ".wav"
		if ResourceLoader.exists(path):
			sounds[key] = load(path)

func set_enabled(value: bool) -> void:
	enabled = value
	if not value:
		player.stop()

func play_cue(key: String) -> void:
	if enabled and sounds.has(key) and sounds[key] != null:
		player.stream = sounds[key]
		player.play()
