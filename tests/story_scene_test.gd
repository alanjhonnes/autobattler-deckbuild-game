extends SceneTree

const ContinueButton = preload("res://app/continue_button.gd")
var failed := false
var main
var flow

func _initialize() -> void:
	run.call_deferred()

func press(key: String) -> void:
	var button := main.screen.find_child(key,true,false) as Button
	if not button or button.disabled:
		failed = true
		printerr("FAIL missing action ",key)
		return
	button.pressed.emit()

func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/story_"+id+".png")

func win() -> bool:
	var arena = flow.page
	arena._process(100)
	print(arena.encounter.title," ",arena.battle.state.outcome," at tick ",arena.battle.state.tick)
	if arena.battle.state.outcome != "Victory":
		failed = true
		return false
	return true

func run() -> void:
	create_timer(60).timeout.connect(quit.bind(1))
	main = load("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	press("Story")
	flow = main.screen
	await capture("start")
	press("Warrior")
	await capture("village")
	press("Quest")
	press("Worldmap")
	await capture("map")
	press("Visitroad")
	press("Enter")
	if not win():
		quit(1)
		return
	press("Skip")
	await capture("reward")
	if flow.page.find_child("Continue",true,false) is ContinueButton:
		printerr("FAIL village return must wait for a click")
		failed = true
	press("Continue")
	press("Quest")
	press("Trainer")
	await capture("trainer")
	var advanced := flow.page.find_child("heavy_blow",true,false) as Button
	if not advanced or not advanced.disabled or advanced.text != "Requires level 3":
		printerr("FAIL trainer must show locked Advanced skills")
		failed = true
	var scroll := flow.page.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
	scroll.scroll_vertical = 2000
	await capture("tiers")
	press("sweep")
	press("Party")
	press("sweep")
	press("Attributes")
	press("Raise0")
	press("Raise1")
	press("Refund1")
	press("Raise0")
	if flow.game.build_for("Hero").remaining() != 7 or flow.game.build_for("Mira").remaining() != 13:
		printerr("FAIL attribute editor did not preserve per-hero budgets")
		failed = true
	await capture("attributes")
	press("Skills")
	await capture("party")
	press("Menu")
	press("Story")
	flow = main.screen
	for key in ["wood","mine","keep"]:
		press("Worldmap")
		press("Visit"+key)
		await capture(key)
		press("Enter")
		if key == "keep":
			await capture("formation")
		for i in flow.game.Region.SITES[key].waves.size():
			if not win():
				quit(1)
				return
			if key == "mine" and i == 0:
				var next = flow.page.find_child("Continue",true,false)
				if next.is_processing():
					printerr("FAIL countdown started before reward reveal")
					failed = true
				flow.page.get_node("Victory")._process(1.42)
				await capture("gains")
				press("Skip")
				next._process(2.0)
				next.mouse_entered.emit()
				next._process(10.0)
				if next.remaining != 3.0:
					printerr("FAIL hover must preserve countdown progress")
					quit(1)
					return
				await capture("countdown")
				next.mouse_exited.emit()
				var prior = flow.page
				next._process(3.0)
				if flow.page == prior or flow.page.battle.state.tick != 0:
					printerr("FAIL countdown did not start the next fight")
					quit(1)
					return
				continue
			if key == "mine" and i == 3:
				flow.page.get_node("Victory")._process(3.5)
				await capture("levels")
			press("Continue")
		if key == "wood":
			press("Quest")
	await capture("end")
	if "keep" not in flow.game.data.cleared:
		failed = true
	press("Worldmap")
	press("Visitroad")
	press("Missionpatrol")
	press("Enter")
	if flow.page.encounter.title != "The lost patrol" or not win():
		quit(1)
		return
	press("Continue")
	if not flow.game.completed("road","patrol"):
		failed = true
	if "--capture" in OS.get_cmdline_user_args():
		for hero in flow.game.data.heroes.values():
			hero.xp = flow.game.Progression.start_xp(20)-1
		press("Village")
		await capture("late")
	print("Story region failed = ",failed)
	quit(int(failed))
