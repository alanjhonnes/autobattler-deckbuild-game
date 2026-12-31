extends SceneTree

const Main := preload("res://app/main.tscn")
const Knowledge := preload("res://app/skill_knowledge.gd")
var failed := false
var count := 0
var port := SubViewport.new()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		failed = true
		printerr("FAIL ",message)


func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		port.get_texture().get_image().save_png("res://.godot/codex-"+id+".png")


func test_resolution(setup) -> void:
	var fresh := Knowledge.new(setup.catalog)
	for outcome in ["cancel","interrupt","resolve"]:
		var sim := BattleSimulation.new(setup.snapshot(),PriorityAI.new())
		var party_size := sim.state.party_size
		sim.skill_resolved.connect(func(actor: int,id: StringName):
			if actor < party_size: fresh.discover(id))
		var cleric := sim.state.units[2]
		check(sim.queue_skill(2,2,0).is_empty(),"queue manual Aegis")
		if outcome == "cancel":
			sim.cancel_pending(2)
			check(not fresh.is_discovered(&"aegis"),"cancelled queue")
			continue
		sim.step()
		if outcome == "interrupt":
			cleric.end_action(false)
		sim.advance(.65)
		check(fresh.is_discovered(&"aegis") == (outcome == "resolve"),"manual "+outcome)


func run() -> void:
	port.size = Vector2i(1920,1080)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var main = Main.instantiate()
	main.save_path = "res://.godot/codex_%d.json" % Time.get_ticks_usec()
	port.add_child(main)
	var path: String = main.knowledge.path
	var book = main.knowledge
	test_resolution(main.setup)
	var total: int = main.setup.catalog.collectibles.size()
	var known: int = main.setup.catalog.starting_knowledge.size()
	check(book.progress() == Vector2i(known,total),"fresh collection")
	check(not book.discover(&"basic_attack") and not book.discover(&"bite"),"exclude non-collectibles")
	await capture("menu")
	main.screen.get_node("Buttons/Codex").pressed.emit()
	var page = main.screen
	check(page.visible_ids.size() == total,"all skills")
	check(page.selected == &"execute","open on the first signature skill")
	for id in book.entries:
		page._select(id)
		check(page.selected == id,"inspect "+String(id))
		var skill: SkillDefinition = book.entries[id].skill
		var detail: String = page._scaling(skill)
		for binding in skill.bindings():
			if binding.rule:
				for line in binding.growth():
					check(detail.contains(line),"typed scaling for "+String(id))
	var execute_text: String = page._scaling(book.entries[&"execute"].skill)
	check(execute_text.contains("312% weapon damage") and execute_text.contains("360% weapon damage"),"Execute percentages")
	page._select(&"execute")
	await capture("all")
	page._category(&"Sorcerer")
	check(page.visible_ids.size() == book.progress(&"Sorcerer").y and &"ignite" in page.visible_ids and &"frostbolt" in page.visible_ids,"profession")
	page._select(&"flame_lance")
	check(not book.is_discovered(&"flame_lance"),"unknown inspection is read-only")
	await capture("sorcerer")
	page._pin()
	check(page.tips.get_child_count() == 1,"pin unknown")
	page.filters[0].select(2)
	page.filters[2].select(2)
	page.filters[3].select(2+page.weapons.find(preload("res://content/weapons/staff.tres")))
	page.search.text = "fire mastery"
	page._filter()
	check(page.visible_ids == [&"flame_lance"],"combined query")
	page.filters[1].select(4)
	page._filter()
	check(page.visible_ids.is_empty(),"empty filter")
	page._clear()
	check(page.visible_ids.size() == total,"clear")
	for state in 4:
		page.filters[0].select(state)
		page._filter()
		check(page.visible_ids.size()==[total,known,total-known,0][state],"state count")
	page._clear()
	for i in range(1,5):
		page.filters[1].select(i)
		page._filter()
		check(not page.visible_ids.is_empty(),"interaction has results")
		for id in page.visible_ids:
			var skill: SkillDefinition = book.entries[id].skill
			check(skill.targets_ally if i==4 else skill.relationships().has(StringName(page.filters[1].text.to_lower())),"interaction match")
	page._clear()
	for i in 5:
		page.filters[4].select(i)
		page._filter()
		for j in range(1,page.visible_ids.size()):
			check(not page._before(page.visible_ids[j],page.visible_ids[j-1]),"ordered results")
	page._clear(&"execute")
	await process_frame
	await process_frame
	page.body.get_node("Links/Link_mark").pressed.emit()
	check(page.selected == &"mark","jump to related skill")
	await process_frame
	await process_frame
	await process_frame
	check(page.scroll.get_global_rect().intersects(page.rows.get_node("mark").get_global_rect()),"related skill scrolled into view")
	page.tips.reset()
	port.size = Vector2i(2560,1080)
	await capture("wide")
	port.size = Vector2i(1920,1080)
	page.get_node("Back").pressed.emit()
	main.start_battle()
	var arena = main.screen
	arena.set_process(false)
	arena._process(.05)
	check(not book.is_discovered(&"aegis"),"start does not discover")
	arena._process(1.1)
	check(book.is_new(&"aegis") and not book.discover(&"aegis"),"resolve once")
	check(arena.get_node("BattleView").discoveries.size() == 1,"one notification")
	await capture("discovery")
	var tick: int = arena.battle.state.tick
	arena.get_node("Controls/Menu").pressed.emit()
	check(main.screen.get_node("Buttons/Codex").text.contains("1 new"),"unread count")
	main.screen.get_node("Buttons/Codex").pressed.emit()
	page = main.screen
	page.filters[0].select(3)
	page._filter()
	check(page.visible_ids == [&"aegis"],"new filter")
	page._select(&"aegis")
	check(not book.is_new(&"aegis") and page.visible_ids.is_empty(),"read on selection")
	page.get_node("Back").pressed.emit()
	main.screen.get_node("Buttons/Resume").pressed.emit()
	check(main.screen == arena and arena.battle.state.tick == tick,"resume unchanged")
	arena._resolved(3,&"sweep")
	check(not book.is_discovered(&"sweep"),"enemy use ignored")
	arena._resolved(0,&"sweep")
	var view = arena.get_node("BattleView")
	check(view.discoveries.size()==2,"simultaneous notices queue")
	view._process(2.5)
	check(view.discoveries.size()==1 and view.discoveries.front().id == &"sweep","next notification")
	main.setup.reset()
	arena.restart()
	var restored := Knowledge.new(main.setup.catalog)
	restored.load_profile(path)
	check(restored.is_discovered(&"aegis") and not restored.is_new(&"aegis"),"permanent knowledge")
	check(restored.is_new(&"sweep"),"unread survives reopening")
	var fresh := Knowledge.new(main.setup.catalog)
	fresh.load_profile(path+".fresh")
	check(not fresh.is_discovered(&"aegis") and fresh.is_discovered(&"heal"),"new profiles use only starting knowledge")
	check(not restored.restore({"version":1,"known":42}),"invalid profile rejected")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	restored = Knowledge.new(main.setup.catalog)
	restored.load_profile(path)
	check(restored.is_discovered(&"aegis"),"backup recovery")
	port.queue_free()
	await process_frame
	for suffix in ["",".bak",".knowledge",".knowledge.bak",".knowledge.fresh",".run",".run.bak"]:
		var file_path: String = path.trim_suffix(".knowledge")+suffix
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
	print("Codex checks ",count," failed ",failed)
	quit(1 if failed else 0)
