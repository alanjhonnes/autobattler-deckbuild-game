extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",why)

func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/expedition_"+id+".png")

func run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = "res://.godot/expedition_test_%d" % Time.get_ticks_usec()
	root.add_child(main)
	main.start_battle()
	var adventure = main.screen
	var original := FileAccess.get_file_as_bytes(main.run_path)
	adventure.open_menu.emit()
	main.screen.get_node("Buttons/Expedition").pressed.emit()
	var page = main.screen
	page.config_seed = 561
	page.game.unlock("Cross-training")
	page.game.unlock("life_flask")
	page._render()
	var schools = page.ui.find_children("*","OptionButton",true,false)[3]
	schools.item_selected.emit(2)
	check(page.starting_secondary == "Ranger","select unlocked secondary before legacy")
	var legacy = page.ui.find_children("*","OptionButton",true,false)[4]
	legacy.item_selected.emit(1)
	check(page.extra == "life_flask","secondary skill available")
	var preview := false
	for label in page.ui.find_children("*","Label",true,false):
		if label.text.contains("Lion's Fortitude, Execute, Life Flask"):
			preview = true
	check(preview,"preview includes both heals")
	await capture("setup")
	var started := Time.get_ticks_msec()
	page._begin()
	check(page.game.party.setup.owner("life_flask") == "Warrior","preview matches starting bar")
	print("Creation including atlas mesh (ms) ",Time.get_ticks_msec()-started)
	await capture("world")
	if "--capture" in OS.get_cmdline_user_args():
		var frames := []
		for frame in 60:
			started = Time.get_ticks_usec()
			page.atlas.terrain.zoom = 1.0 + sin(PI*frame/60.0)*0.7
			page.atlas._project()
			await RenderingServer.frame_post_draw
			frames.append((Time.get_ticks_usec()-started)/1000.0)
		frames.sort()
		print("Zoom median %.1f ms, p95 %.1f ms, static peak %.1f MiB" % [frames[30],frames[56],OS.get_static_memory_peak_usage()/1048576.0])
		page.atlas.center()
	page._edit()
	await capture("party")
	page._back()
	var slot: String = page.game.path
	page.game.path = slot + "/unavailable"
	page._commit(1)
	check(page.failure and not page.fight,"commit failure blocks combat")
	page.game.path = slot
	page._save()
	check(not page.failure and page.fight != null,"retry committed fight")
	var original_battle = page.fight.battle
	page.fight.restart()
	check(original_battle == page.fight.battle,"restart disabled")
	main.knowledge.discover(&"sweep")
	page.game.path = slot + "/unavailable"
	page.fight._resolved(0,&"sweep")
	check(page.failure and not page.fight.visible,"failed discovery pauses battle")
	page.game.path = slot
	page._save()
	check(not page.failure and page.fight.visible and original_battle == page.fight.battle,"discovery retry keeps live fight")
	await capture("battle")
	main._leave_expedition()
	main._expedition()
	check(page == main.screen,"resume screen")
	var resumed = preload("res://expedition/run.gd").new()
	resumed.load_slot(main.save_path+".expedition")
	check(resumed.phase=="fight" and resumed.node==1,"resume committed battle")
	check("sweep" in resumed.profile,"Codex-known discovery persists mid-fight")
	var arena = page.fight.get_node("BattleView/Arena")
	var scenery = arena.world
	for i in 1000:
		if page.fight.recap_left > 0.0 or page.game.phase!="fight":
			break
		page.fight._process(0.1)
	check(page.fight.recap_left > 0.0 and page.game.threat==0 and page.game.party.xp==0,"first victory starts recap without clearing location")
	var winner: CombatantState = page.fight.battle.state.units[0]
	var health := winner.health
	var energy := winner.energy
	var cooldown := winner.loadout.slots[0].work_remaining
	winner.health = 1
	winner.energy = 15
	winner.loadout.slots[0].work_remaining = 13
	page.fight._process(page.fight.recap_left/page.fight.speed)
	check(page.fight.stage==1 and page.fight.walk_left>0.0 and arena.world==scenery,"walk to the second fight in the same arena")
	var next: CombatantState = page.fight.battle.state.units[0]
	check(next.health==ceili(next.max_health*0.2) and next.energy==15 and next.loadout.slots[0].work_remaining==13,"carry resources and apply revival floor")
	# Restore the actual result to finish the opening node with the live party.
	next.health = maxi(health,ceili(next.max_health*0.2))
	next.energy = energy
	next.loadout.slots[0].work_remaining = cooldown
	resumed.load_slot(slot)
	check(resumed.party.vitals.is_empty() and resumed.combat_route(1)[0].id==original_battle.state.encounter_id,"relaunch starts the whole location from the original state")
	for i in 1000:
		if page.game.phase!="fight":
			break
		page.fight._process(0.1)
	check(page.game.phase=="reward","opening victory")
	page._leave_fight()
	await capture("reward")
	if page.game.phase=="reward":
		page._claim(page.game.offers[0])
		check(page.game.threat==1,"reward once")
		for id in ["Cleric","Ranger","Sorcerer"]:
			page.game.party.recruit(id)
		page._commit(2)
		check(page.game.phase=="camp","open camp")
		page._inspect("Sorcerer")
		page._swap("Ranger")
		await capture("camp")
		var camp = preload("res://expedition/run.gd").new()
		camp.load_slot(main.save_path+".expedition")
		check(camp.phase=="camp" and camp.party.active==["Warrior","Cleric","Sorcerer"],"restore reserve swap")
		page._back()
		# Advance through a real connected frontier without replaying animation.
		for id in [8,16,24,25,26,27,28]:
			check(page.game.commit(id),"commit route %d" % id)
			if page.game.phase=="fight":
				var result := BattleState.new(page.game.battle(id))
				result.outcome = "Victory"
				page.game.resolve(result)
			if page.game.phase=="reward":
				page.game.claim(page.game.offers[0])
			elif page.game.phase=="camp":
				page.game.phase = "atlas"
		page._render()
		await capture("late")
		page._commit(page.game.world.boss)
		await capture("boss")
		var locked = preload("res://expedition/run.gd").new()
		locked.load_slot(main.save_path+".expedition")
		check(locked.phase=="fight" and locked.node==32,"final boss checkpoint")
		for i in 2000:
			if page.game.phase!="fight":
				break
			page.fight._process(0.1)
		check(page.game.phase in ["legacy","defeat"],"final confrontation resolves")
		page._leave_fight()
		await capture("result")
		if page.game.phase=="legacy":
			page._claim(page.game.offers[0])
		var finished = preload("res://expedition/run.gd").new()
		finished.load_slot(main.save_path+".expedition")
		check(finished.phase==page.game.phase,"finished state persists")
		main._leave_expedition()
		check(original == FileAccess.get_file_as_bytes(main.run_path),"Adventure file untouched")
		main._resume()
		check(main.screen == adventure,"original Adventure still resumable")
	main.queue_free()
	await process_frame
	print("Expedition scene failed = ",failed)
	quit(int(failed))
