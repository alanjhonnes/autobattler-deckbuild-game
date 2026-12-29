extends SceneTree

var main
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ", message)

func fresh(mode: String) -> void:
	var resume := main.screen.get_node("Buttons/"+mode) as Button
	var start := main.screen.get_node("Buttons/New"+mode) as Button
	check(resume.get_rect().end.x < start.position.x and start.get_rect().end.x <= 492, mode+" buttons fit")
	start.pressed.emit()
	var dialog := main.screen.get_child(-1) as ConfirmationDialog
	dialog.get_ok_button().pressed.emit()

func run() -> void:
	main = preload("res://app/main.tscn").instantiate()
	var path := "res://.godot/new_game_%d" % Time.get_ticks_usec()
	main.save_path = path
	root.add_child(main)
	main.screen.get_node("Buttons/Story").pressed.emit()
	main.screen.page._choose("Warrior")
	var old_story = main.screen.game
	main.screen.menu.emit()
	fresh("Story")
	check(main.screen.game.data.is_empty(), "fresh story starts at hero selection")
	main.screen.menu.emit()
	check(main.story == old_story, "back preserves story")
	fresh("Story")
	main.screen.page._choose("Warrior")
	main.screen.menu.emit()
	check(main.story != old_story and main.story.path == main.save_path+".story", "replace story")
	main.screen.get_node("Buttons/Expedition").pressed.emit()
	main.screen._begin()
	var old_run = main.screen
	main.screen.menu.emit()
	fresh("Expedition")
	check(main.screen.game.phase == "setup" and main.screen.game.profile.is_empty(), "fresh expedition setup")
	main.screen.menu.emit()
	check(main.expedition_screen == old_run, "back preserves expedition")
	fresh("Expedition")
	main.screen._begin()
	check(main.expedition_screen == null and main.screen.game.path == main.save_path+".expedition", "replace expedition")
	main.queue_free()
	await process_frame
	for suffix in [".story",".story.bak",".expedition",".expedition.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Fresh starts failed = ",failed)
	quit(int(failed))
