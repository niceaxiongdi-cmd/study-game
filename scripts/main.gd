extends Node2D
const Run = preload("res://scripts/core/run_manager.gd")
const GamePanel = preload("res://scripts/ui/game_panel.gd")
const Presenter = preload("res://scripts/battle/battle_presenter.gd")

var run = Run.new()
var panel = GamePanel.new()
var presenter = Presenter.new()

func _ready() -> void:
	add_child(presenter)
	add_child(panel)
	panel.intent.connect(handle_intent)
	run.changed.connect(refresh)
	run.room_started.connect(presenter.start_room)
	run.attack_performed.connect(presenter.play_attack)
	# The current prototype explicitly enables draft educational content.
	run.initialize(true)
	refresh()

func refresh() -> void:
	var view = run.snapshot()
	panel.render(view)
	presenter.set_view(view)

func handle_intent(action: String, args: Array) -> void:
	match action:
		"start": run.start(args[0])
		"answer": run.submit(args[0], args[1], args[2])
		"retry": run.retry(args[0], args[1])
		"hint": run.hint(args[0], args[1])
		"continue": run.continue_after(args[0], args[1])
		"reward": run.choose_reward(args[0], args[1])
		"menu": run.menu()
		"review": run.review()
		"next_review": run.next_review(args[0])
