extends SceneTree

var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",reason)


func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + id + ".png")


func pointer(pos: Vector2, held := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	move.relative = pos - root.get_mouse_position()
	root.push_input(move,true)


func press(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = pos
	event.global_position = pos
	root.push_input(event,true)


func run() -> void:
	var main = load("res://app/main.tscn").instantiate()
	main.save_path = "res://.godot/menu_test_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	await capture("menu")
	check(main.screen.name == "MainMenu","menu first")
	check(main.screen.has_node("Buttons/Tools") and not main.screen.has_node("Buttons/BattleSandbox"),"One Tools entry")
	main.screen.get_node("Buttons/Tools").pressed.emit()
	await capture("tools")
	var tools = main.screen.get_node("Buttons/ToolScroll/List")
	check(tools.get_child_count() == main.screen.TOOLS.size(),"All tools in the submenu")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	main.screen._unhandled_input(cancel)
	check(main.screen.get_node("Buttons/Tools").has_focus(),"Escape returns focus to Tools")
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/Back").pressed.emit()
	main.screen.get_node("Buttons/Settings").pressed.emit()
	var meter = main.get_node("Overlay/FPS")
	var toggle = main.screen.get_node("Buttons/FPS")
	check(not meter.visible,"FPS hidden by default")
	toggle.pressed.emit()
	check(meter.visible and meter.text.ends_with(" FPS"),"FPS shown immediately")
	toggle.pressed.emit()
	check(not meter.visible,"FPS hidden immediately")
	toggle.pressed.emit()
	main.screen.get_node("Buttons/Speed").pressed.emit()
	var combat_slider = main.screen.find_child("Combat",true,false)
	combat_slider.value = 42
	main.screen.find_child("Music",true,false).value = 35
	check(root.get_node("Feedback").levels.Combat == 42,"live combat slider")
	root.get_node("Feedback").save_timer.timeout.emit()
	await capture("options")
	main.screen.get_node("Buttons/Back").pressed.emit()
	main.screen.get_node("Buttons/Party").pressed.emit()
	await capture("party")
	var editor = main.screen
	var passive = editor.get_node("Items/Passive")
	check(passive.text == "Warrior's Endurance", "primary passive displayed")
	passive.item_selected.emit(0)
	check(main.setup.snapshot().party[0].passive == null, "passive can be removed independently")
	editor.get_node("Items/Passive").item_selected.emit(1)
	check(main.setup.snapshot().party[0].passive.id == &"warriors_endurance", "passive can be re-equipped")
	var primary = editor.get_node("Items/Primary")
	check(primary.item_count == 6,"all primaries offered")
	primary.item_selected.emit(3)
	check(main.setup.roster.Warrior.primary.id == "Paladin" and editor.get_node("Items/Weapon").text == "Two-handed hammer","primary changes preview and weapon")
	check(main.setup.bars.Warrior == [&"hammerfall",&"rally",&"sacred_ward"],"starter bar in priority order")
	editor.get_node("Reset").pressed.emit()
	editor.get_node("Reset").pressed.emit()
	editor.get_node("Level").item_selected.emit(9)
	check(main.setup.snapshot().party[0].max_health == 550,"level selection")
	editor.get_node("Level").item_selected.emit(0)
	check(editor.get_node("Items/Weapon").disabled,"primary alone has one weapon")
	var picker = editor.get_node("Items/Secondary")
	check(picker.item_count == 6,"none plus five other professions")
	for i in picker.item_count:
		if picker.get_item_metadata(i) == "Sorcerer":
			picker.item_selected.emit(i)
			break
	editor.get_node("Items/Raise1").pressed.emit()
	editor.get_node("Items/Raise1").pressed.emit()
	editor.get_node("Items/Raise0").pressed.emit()
	editor.get_node("Library/Skills/Skill_fireball").pressed.emit()
	editor.get_node("Items/Slot1").pressed.emit()
	await capture("secondary")
	check(main.setup.owner(&"fireball") == "Warrior","secondary equipped")
	var weapon = editor.get_node("Items/Weapon")
	check(not weapon.disabled and weapon.item_count == 2 and weapon.get_item_text(1) == "Staff","weapon options reflect professions")
	weapon.item_selected.emit(1)
	check(main.setup.owner(&"execute") == "" and main.setup.owner(&"fireball") == "Warrior","switch keeps spells")
	await capture("weapon_setup")
	editor.get_node("Start").pressed.emit()
	main.screen.set_process(false)
	check(main.screen.get_node("BattleView").cards[0].actor.weapon.id == &"Staff","battle art uses staff")
	await capture("weapon_battle")
	main.screen.get_node("Controls/Party").pressed.emit()
	editor = main.screen
	editor.get_node("Items/Secondary").item_selected.emit(0)
	check(editor.get_node("Items/Weapon").text == "Two-handed sword","fallback after removing secondary")
	editor.get_node("Library/Skills/Skill_execute").pressed.emit()
	check(main.setup.owner(&"fireball") == "" and main.setup.builds.Warrior.remaining() == 10,"refund on removal")
	editor.get_node("Items/Refund0").pressed.emit()
	for index in [1,2,3,0]:
		editor.get_node("Encounter").select(index)
		editor.get_node("Encounter").item_selected.emit(index)
		check(main.setup.snapshot().enemies.size() == [1,3,3,9][index],"encounter selection")
		if index == 3:
			editor.get_node("Items/OpeningFocus").item_selected.emit(9)
			check(main.setup.snapshot().opening_focus == 8,"focus last guard")
		if index == 2:
			editor.get_node("Items/OpeningFocus").item_selected.emit(2)
			check(main.setup.snapshot().opening_focus == 1, "set opening focus")
			await capture("scouting")
	editor.get_node("Items/Cleric").pressed.emit()
	editor.get_node("Filter").select(5)
	editor.get_node("Filter").item_selected.emit(5)
	check(editor.has_node("Library/Skills/Skill_heal") and not editor.has_node("Library/Skills/Skill_mark"),"support filter")
	editor.get_node("Library/Skills/Skill_heal").pressed.emit()
	check(main.setup.owner(&"heal").is_empty(),"unequip heal")
	editor.get_node("Library/Skills/Skill_heal").pressed.emit()
	editor.get_node("Items/Earlier2").pressed.emit()
	editor.get_node("Items/Earlier1").pressed.emit()
	check(main.setup.formation[0] == "Cleric","Cleric front")
	editor.get_node("Items/Later0").pressed.emit()
	editor.get_node("Items/Later1").pressed.emit()
	editor.get_node("Filter").select(0)
	editor.get_node("Filter").item_selected.emit(0)
	await capture("cleric")
	editor.get_node("Items/Warrior").pressed.emit()
	editor.get_node("Library/Skills/Skill_heal").pressed.emit()
	check(main.setup.owner(&"heal") == "Cleric","heal restricted")
	var origin: Vector2 = editor.get_node("Library/Skills/Skill_keen_strike").get_global_rect().get_center()
	var destination: Vector2 = editor.get_node("Items/Slot2").get_global_rect().get_center()
	# Drag an unequipped skill into the active bar.
	pointer(origin)
	press(origin,true)
	pointer(origin - Vector2(30,0),true)
	await process_frame
	pointer(destination,true)
	await process_frame
	press(destination,false)
	await process_frame
	check(main.setup.owner(&"keen_strike") == "Warrior", "pointer drag from library")
	editor.get_node("Items/Ranger").pressed.emit()
	editor.get_node("Items/Mode1").pressed.emit()
	editor.get_node("Items/Up1").pressed.emit()
	check(editor.get_node("Items/Mode0").text == "Manual","manual reservation follows reorder")
	check(main.setup.bars.Ranger[0] == &"interrupt","reorder")
	editor.get_node("Library/Skills/Skill_keen_strike").pressed.emit()
	editor.get_node("Library/Skills/Skill_quick_strike").pressed.emit()
	editor.get_node("Library/Skills/Skill_heavy_blow").pressed.emit()
	check(main.setup.bars.Ranger.size() == 5,"equip")
	editor.get_node("Items/Warrior").pressed.emit()
	editor.get_node("Library/Skills/Skill_mark").pressed.emit()
	check(main.setup.owner(&"mark") == "Warrior" and main.setup.bars.Ranger.size() == 4,"transfer")
	editor.get_node("Library/Skills/Skill_interrupt").pressed.emit()
	check(main.setup.owner(&"interrupt") == "Ranger","restriction")
	editor.get_node("Items/Remove1").pressed.emit()
	check(main.setup.owner(&"mark").is_empty(),"remove")
	editor.get_node("Items/Later0").pressed.emit()
	editor.get_node("Filter").item_selected.emit(4)
	check(editor.has_node("Library/Skills/Skill_execute") and not editor.has_node("Library/Skills/Skill_keen_strike"),"synergy filter")
	editor.get_node("Filter").item_selected.emit(0)
	editor.search.text = "Keen"
	editor.search.text_changed.emit("Keen")
	check(editor.has_node("Library/Skills/Skill_keen_strike") and not editor.has_node("Library/Skills/Skill_mark"),"search")
	editor.search.clear()
	editor.search.text_changed.emit("")
	editor.get_node("Items/Ranger").pressed.emit()
	editor.get_node("Encounter").select(1)
	editor.get_node("Encounter").item_selected.emit(1)
	editor.get_node("Items/OpeningFocus").item_selected.emit(1)
	editor.get_node("Items/Secondary").item_selected.emit(3)
	await capture("party_custom")
	var reload_scene = load("res://app/main.tscn").instantiate()
	reload_scene.save_path = main.save_path
	root.add_child(reload_scene)
	check(reload_scene.get_node("Overlay/FPS").visible,"FPS preference restored")
	check(reload_scene.setup.snapshot().party[0].secondary.title == "Paladin","secondary persisted")
	check(reload_scene.setup.snapshot().party[0].priorities[0].manual_only, "reservation restored")
	check(reload_scene.setup.serialize() == main.setup.serialize() and reload_scene.speed == 2, "fresh session restored")
	reload_scene.queue_free()
	await process_frame
	const ProfileStore = preload("res://app/save_store.gd")
	var profile := ProfileStore.read(main.save_path)
	var incomplete := profile.duplicate(true)
	incomplete.audio.erase("Music")
	incomplete.speed = 1
	check(ProfileStore.write(main.save_path,incomplete),"stage incomplete settings with a current backup")
	var recovered = load("res://app/main.tscn").instantiate()
	recovered.save_path = main.save_path
	root.add_child(recovered)
	check(recovered.speed == 2 and recovered.setup.serialize() == main.setup.serialize(),"reject missing audio channels and load current backup")
	recovered.queue_free()
	check(ProfileStore.write(main.save_path,profile,false),"restore valid primary settings")
	var saved = JSON.parse_string(JSON.stringify(main.setup.serialize()))
	check(not main.setup.restore({"formation":["Warrior","Warrior"],"bars":{"Warrior":[]}}),"reject corrupt save")
	main.setup.reset()
	check(not main.setup.restore({"formation":["Ranger","Warrior"],"bars":{"Warrior":[],"Ranger":["mark"]}}),"unsupported legacy save")
	check(main.setup.formation == ["Warrior","Ranger","Cleric"] and main.setup.bars.Cleric.size() == 3,"rejected save leaves defaults intact")
	check(main.setup.restore(saved),"save round trip")
	editor.get_node("Start").pressed.emit()
	var battle = main.screen
	battle.set_process(false)
	await process_frame
	check(battle.battle.state.focus_id == 3,"saved opening focus")
	var bomber = battle.get_node("BattleView").cards[4]
	var point: Vector2 = bomber.actor.global_position - Vector2(0,60)
	pointer(point)
	press(point,true)
	press(point,false)
	check(battle.battle.state.focus_id == 4,"click Bombardier")
	battle._process(0.5)
	await capture("custom_battle")
	battle.pause_button.pressed.emit()
	check(battle.orders.hero.definition.title == "Ranger","front selected")
	var cards = battle.get_node("BattleView").cards
	var buttons = battle.orders.controls
	check(not battle.orders.skills.visible,"battle starts without command panel")
	for pos in [cards[0].get_global_rect().get_center(),buttons[0].get_global_rect().get_center(),point,cards[2].get_global_rect().get_center(),buttons[2].get_global_rect().get_center(),cards[0].get_global_rect().get_center()]:
		pointer(pos)
		press(pos,true)
		press(pos,false)
		await process_frame
	check(battle.battle.state.units[0].pending != null and battle.battle.state.units[2].pending != null,"two manual orders while paused")
	await capture("orders")
	battle.orders.click_unit(2)
	battle.orders.cancel.pressed.emit()
	check(battle.battle.state.units[2].pending == null and battle.battle.state.units[0].pending != null,"clear selected only")
	battle.pause_button.pressed.emit()
	check(battle.battle.state.units.size() == 6, "six actors")
	check(battle.battle.state.tick == 60,"saved speed")
	check(battle.encounter.party[0].title == "Ranger" and battle.encounter.party[0].priorities.size() == 4,"battle uses setup")
	check(main.encounter.party[0].title == "Warrior" and main.encounter.party[1].priorities.size() == 2,"definitions unchanged")
	battle.restart()
	check(battle.battle.state.units[0].definition.title == "Ranger" and battle.battle.state.units[0].pending == null,"retry clears orders")
	battle.get_node("Controls/Party").pressed.emit()
	main.screen.get_node("Reset").pressed.emit()
	main.screen.get_node("Reset").pressed.emit()
	check(main.setup.reserved.is_empty() and main.setup.formation[0] == "Warrior" and main.setup.owner(&"mark") == "Ranger","restore defaults")
	main.screen.get_node("Back").pressed.emit()
	main.screen.get_node("Buttons/Party").pressed.emit()
	main.screen.get_node("Start").pressed.emit()
	var arena = main.screen
	arena.set_process(false)
	arena._process(1)
	var tick: int = arena.battle.state.tick
	main.screen.get_node("Controls/Menu").pressed.emit()
	await process_frame
	check(main.screen.name == "MainMenu" and main.screen.has_node("Buttons/Resume"),"return to menu")
	main.screen.get_node("Buttons/Resume").pressed.emit()
	check(main.screen == arena and main.screen.battle.state.tick == tick, "return to same battle")
	while not arena.recap_left and (not arena.battle.state.outcome or arena.finish_left > 0.):
		arena._process(0.1)
	check(arena.recap_left > 0,"quick start advances")
	main.screen.get_node("Controls/Menu").pressed.emit()
	main.screen.get_node("Buttons/Resume").pressed.emit()
	arena._process(1.0)
	check(arena.walk_left > 0,"resume recap into walk")
	main.screen.get_node("Controls/Menu").pressed.emit()
	main.screen.get_node("Buttons/Resume").pressed.emit()
	check(main.screen == arena and arena.stage == 1,"travel resume")
	main.screen.get_node("Controls/Party").pressed.emit()
	main.screen.get_node("Items/Later0").pressed.emit()
	main.screen.get_node("Back").pressed.emit()
	check(main.screen.has_node("Buttons/Resume"), "editing defaults preserves independent adventure")
	var fresh = load("res://app/main.tscn").instantiate()
	fresh.save_path = main.save_path
	main.hide()
	root.add_child(fresh)
	fresh.screen.get_node("Buttons/Resume").pressed.emit()
	check(root.get_node("Feedback").levels.Combat == 42,"volume survives a reload")
	check(root.get_node("Feedback").levels.Music == 35,"score volume survives a reload")
	var restored = fresh.screen
	restored.set_process(false)
	check(restored.stage == 1 and restored.session.run.xp == 500,"resume after closing")
	restored._process(800)
	print("Default wins ",restored.session.run.completed, " result ",restored.battle.state.outcome)
	check(restored.camp != null and restored.session.run.completed == 10,"default party reaches camp")
	if restored.camp:
		var pending = load("res://app/main.tscn").instantiate()
		pending.save_path = main.save_path
		fresh.hide()
		root.add_child(pending)
		pending.screen.get_node("Buttons/Resume").pressed.emit()
		check(pending.screen.camp != null and pending.screen.session.run.completed == 10, "reopen pending camp")
		fresh.queue_free()
		fresh = pending
		restored = fresh.screen
		restored.set_process(false)
		restored.camp.content.get_node("Raise0").pressed.emit()
		await capture("camp")
		restored.camp.get_node("Continue").pressed.emit()
		check(restored.stage == 10 and restored.session.run.party.builds.Warrior.remaining() == 24,"spend and continue")
		await capture("after_camp")
	var store = preload("res://app/save_store.gd")
	var saved_run: Dictionary = store.read(main.run_path)
	check(saved_run.get("camp") == false and saved_run.get("completed") == 10, "persist confirmed camp")
	var interrupted := FileAccess.open(main.run_path+".tmp",FileAccess.WRITE)
	interrupted.store_string("{")
	interrupted.close()
	var backup = load("res://app/main.tscn").instantiate()
	backup.save_path = main.save_path
	root.add_child(backup)
	check(backup.checkpoint != null and not backup.checkpoint.at_camp,"ignore partial write")
	backup.queue_free()
	var broken := FileAccess.open(main.run_path,FileAccess.WRITE)
	broken.store_string("{}")
	broken.close()
	backup = load("res://app/main.tscn").instantiate()
	backup.save_path = main.save_path
	root.add_child(backup)
	check(backup.checkpoint != null and backup.checkpoint.at_camp, "recover last good camp")
	backup.queue_free()
	fresh.queue_free()
	for suffix in ["",".bak",".run",".run.bak",".run.tmp",".knowledge",".knowledge.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(main.save_path+suffix))
	main.queue_free()
	await process_frame
	print("Menu and party checks finished. Failed = ",failed)
	quit(1 if failed else 0)
