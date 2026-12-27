extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",why)

func press(view: Node, key: String) -> void:
	var button := view.find_child(key,true,false) as Button
	if not button or button.disabled:
		check(false,"missing or disabled "+key)
		return
	button.pressed.emit()

func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/expedition_"+id+".png")

func check_loadout() -> void:
	var page := preload("res://app/expedition_controller.gd").new()
	for id in ["life_flask","interrupt","heavy_blow","mark","purify","lions_fortitude"]:
		page.game.unlock(id)
	root.add_child(page)
	check(page.ui.find_child("StartingPassive",true,false).disabled,"passive locked before milestone")
	page.game.unlock("Cross-training")
	page._render()
	var passives := page.ui.find_child("StartingPassive",true,false) as OptionButton
	check(passives.item_count==2,"only empty and primary passive")
	passives.item_selected.emit(1)
	check(page.starting_passive=="Warrior","choose primary passive")
	press(page.ui,"NextHero")
	check(page.starting_passive=="" and page.ui.unit.passive==null,"changing primary clears the old passive")
	press(page.ui,"PreviousHero")
	page.ui.find_child("StartingPassive",true,false).item_selected.emit(1)
	page.ui.find_child("Secondary",true,false).item_selected.emit(2)
	check(page.ui.find_child("StartingPassive",true,false).item_count==2 and page.starting_passive=="Warrior","secondary adds no passive")
	var picker := page.ui.find_child("Weapon",true,false) as OptionButton
	check(picker.get_item_icon(0)!=null and page.ui.find_child("Starter",true,false).get_item_icon(0)!=null,"weapon and profession icons")
	for i in picker.item_count:
		if picker.get_item_text(i)=="Bow":
			picker.item_selected.emit(i)
			break
	press(page.ui,"EditSkills")
	check(page.ui.find_child("Pickexecute",true,false)==null,"sword skill removed for bow")
	check(page.ui.find_child("Pickpurify",true,false)==null,"other professions excluded")
	for id in ["interrupt","life_flask","mark","heavy_blow"]:
		press(page.ui,"Pick"+id)
	press(page.ui,"Slot0")
	press(page.ui,"Pickinterrupt")
	check(page.ui.find_child("Spare",true,false)==null,"no spare skill option")
	var expected := ["interrupt","lions_fortitude","life_flask","mark","heavy_blow"]
	check(page.starting_bar==expected,"five skills in chosen order")
	await capture("skills")
	press(page.ui,"Done")
	await capture("loadout")
	press(page.ui,"Begin")
	var restored := preload("res://expedition/run.gd").new()
	check(restored.restore(JSON.parse_string(JSON.stringify(page.game.snapshot()))),"restore starting build")
	var hero := restored.combat_route(1)[0].party[0]
	check(hero.passive==restored.party.setup.templates[&"Warrior"].primary.passive,"selected passive reaches first fight after reload")
	var setup := restored.party.setup
	check(setup.equip_passive("Warrior","") and not setup.equipped_passive("Warrior"),"remove starter passive")
	check(setup.equip_passive("Warrior","hero/Warrior"),"restore starter passive")
	setup.grant_passive("Warrior")
	check(setup.passive_options("Warrior").size()==2 and setup.equipped_passive("Warrior")==hero.passive,"guardian preserves primary passive")
	check(not restored.party.setup.copies.has(&"lions_fortitude#2"),"no repeated starting heal")
	check(hero.secondary.id==&"Ranger" and hero.equipment.title=="Bow","restore secondary and weapon")
	var actual := hero.priorities.map(func(rule): return String(rule.skill.id))
	check(actual==expected,"first encounter priorities match preview, got "+str(actual))
	check(hero.copy_ids.map(func(key): return String(key))==expected,"first encounter uses selected copies "+str(hero.copy_ids))
	page.queue_free()
	await process_frame

func run() -> void:
	var controller = preload("res://app/expedition_controller.gd")
	check(controller._arena("ashlands","Elite").id == &"crimson","elite battlefield")
	check(controller._arena("ashlands","Battle").id == &"ashlands","regular pass")
	check(controller._arena("forest","Elite").id == &"forest","other biomes keep their arenas")
	check(controller._arena("waystation","Battle").id == &"waystation","named Waystation still resolves")
	check(controller._arena("","Battle").id == &"emerald_steppe","unassigned fights use the default plain")
	await check_loadout()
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
	press(page.ui,"NextHero")
	check(page.starter=="Cleric","cycle through unlocked heroes")
	press(page.ui,"PreviousHero")
	press(page.ui,"Challenge0")
	check(page.flags==[0],"select a challenge")
	press(page.ui,"Challenge0")
	var schools = page.ui.find_child("Secondary",true,false)
	schools.item_selected.emit(2)
	check(page.starting_secondary == "Ranger","select unlocked secondary before legacy")
	press(page.ui,"EditSkills")
	press(page.ui,"Picklife_flask")
	press(page.ui,"Done")
	check("life_flask" in page.starting_bar,"secondary skill available")
	var preview := false
	for label in page.ui.find_children("*","Label",true,false):
		if label.text.contains("Lion's Fortitude, Execute, Life Flask"):
			preview = true
	check(preview,"preview includes both heals")
	press(page.ui,"Legacy")
	check(page.ui.find_child("LegacyList",true,false)!=null,"legacy collection opens")
	press(page.ui,"Back")
	check(page.starter=="Warrior" and page.starting_secondary=="Ranger" and "life_flask" in page.starting_bar and page.config_seed==561,"legacy collection preserves setup")
	await capture("setup")
	var started := Time.get_ticks_msec()
	press(page.ui,"Begin")
	check(page.game.party.setup.owner("life_flask") == "Warrior","preview matches starting bar")
	print("Creation including atlas mesh (ms) ",Time.get_ticks_msec()-started)
	await capture("world")
	check(page.selected==1 and page.ui.stages.size()==3,"first preview shows three fights")
	press(page.ui,"Fight2")
	check(page.ui.expanded==2 and page.ui.find_child("Scouting",true,false)!=null,"inspect final fight")
	press(page.ui,"Tab2")
	press(page.ui,"Route1")
	press(page.ui,"Tab1")
	check(page.game.threat==0 and page.game.phase=="atlas" and page.ui.offers==page.game.choices(1),"route and reward scouting is free")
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
	press(page.ui,"ZoomIn")
	var zoom: float = page.atlas.terrain.zoom
	press(page.ui,"Party")
	press(page.ui,"Attributes")
	var points: int = page.game.party.setup.builds.Warrior.remaining()
	press(page.ui,"Raise0")
	check(page.attributes and page.game.party.setup.builds.Warrior.remaining()<points,"spend attribute points")
	press(page.ui,"Refund0")
	press(page.ui,"Skills")
	press(page.ui.find_child("Slot0",true,false),"Down")
	check(page.game.party.setup.bars.Warrior[1]=="lions_fortitude","change skill priority")
	press(page.ui.find_child("Slot1",true,false),"Up")
	press(page.ui.find_child("Slot1",true,false),"Mode")
	check(&"execute" in page.game.party.setup.reserved,"toggle manual mode")
	press(page.ui.find_child("Slot1",true,false),"Mode")
	await capture("party")
	press(page.ui,"Return")
	check(page.ui.tab==1 and page.selected==1 and page.atlas.terrain.zoom==zoom and zoom>1,"party returns to the same map preview")
	press(page.ui,"Recenter")
	var slot: String = page.game.path
	page.game.path = slot + "/unavailable"
	press(page.ui,"Enter")
	check(page.failure and not page.fight,"commit failure blocks combat")
	page.game.path = slot
	press(page.ui,"Retry")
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
	check(page.fight.finish_left > 0. and not page.fight.has_node("Continue"),"save precedes reveal")
	page.fight._process(page.fight.finish_left)
	await capture("cleared")
	press(page.fight,"Continue")
	await capture("reward")
	if page.game.phase=="reward":
		var revision: int = page.game.revision
		press(page.ui,"Choice1")
		check(page.reward_index==1 and page.game.revision==revision and page.game.phase=="reward","preview without claiming")
		press(page.ui,"Choice0")
		press(page.ui,"Claim")
		check(page.game.threat==1,"reward once")
		for id in ["Cleric","Ranger","Sorcerer"]:
			page.game.party.recruit(id)
		page._commit(2)
		check(page.game.phase=="camp","open camp")
		press(page.ui,"Hero3")
		check(page.inspected=="Sorcerer" and page.game.party.active.has("Ranger"),"reserve selection previews without swapping")
		press(page.ui,"Swap2")
		var field: LineEdit = page.ui.find_child("Search",true,false)
		field.text_changed.emit("mark")
		press(page.ui,"Compatible")
		check(page.ui.pool.get_child_count()==1,"filter compatible reserve skills")
		press(page.ui,"Copymark")
		check(page.game.party.setup.owner(&"mark")=="Sorcerer","transfer skill from a reserve")
		press(page.ui.find_child("Slot3",true,false),"Remove")
		press(page.ui,"Hero2")
		press(page.ui,"Copymark")
		press(page.ui,"Hero3")
		press(page.ui,"Compatible")
		var search := page.ui.find_child("Search",true,false) as LineEdit
		search.text = ""
		search.text_changed.emit("")
		check(page.game.party.setup.owner(&"mark")=="Ranger","unequip and return reserve skill")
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
		check(page.fight.session.boss_finale,"Heart gets a boss finish on its last wave")
		var boss_arena = page.fight.get_node("BattleView/Arena")
		check(boss_arena.level == preload("res://content/arenas/ashlands.tres"),"final boss uses Cinderfall Pass")
		check(not boss_arena.level.reflections,"dry basalt battlefield")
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
			press(page.ui,"Claim")
		await capture("summary")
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
