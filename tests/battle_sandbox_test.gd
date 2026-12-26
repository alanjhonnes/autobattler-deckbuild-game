extends SceneTree

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, reason: String) -> void:
	if condition: return
	failures += 1
	printerr("FAIL ",reason)


func _capture(title: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/sandbox-"+title+".png")


func _choose(lab, key: String, title: String) -> void:
	var picker: OptionButton = lab.inspector.get_node(key)
	for i in picker.item_count:
		if picker.get_item_text(i) == title:
			picker.select(i)
			picker.item_selected.emit(i)
			return
	check(false,"Missing option "+title)


func _customize(lab) -> void:
	lab._reset(0)
	_choose(lab,"Skill1","Fireball")
	check(lab.launch.disabled,"Warn on incompatible profession")
	_choose(lab,"Secondary","Sorcerer")
	lab.inspector.get_node("Fire Mastery").value = 5
	check(not lab.launch.disabled,"Secondary profession qualifies")
	_choose(lab,"Weapon","Staff")
	check(lab.launch.disabled,"Warn on missing weapon")
	_choose(lab,"Skill0","—")
	_choose(lab,"Passive",lab.inspector.get_node("Passive").get_item_text(1))
	lab._select(1,0)
	_choose(lab,"Template","Bombardier")
	lab.inspector.get_node("level").value = 8
	var fight: EncounterDefinition = lab.setup.snapshot()
	check(fight.party[0].passive != null and fight.party[0].priorities[0].skill.id == &"fireball","Ordered priorities and passive")
	check(fight.enemies[0].max_health > lab.setup.units["Bombardier"].max_health,"Scaled enemy")
	lab._start()
	lab.battle._process(2)
	lab.battle.edit_party.emit()


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	var original = main.setup.serialize()
	main.screen.get_node("Buttons/BattleSandbox").pressed.emit()
	var lab = main.screen
	lab.preset_path = "res://.godot/sandbox-test.json"
	lab.presets = {}
	await process_frame
	await _capture("setup")
	_customize(lab)
	for index in lab.setup.CATALOG.encounters.size():
		lab.fight_picker.select(index)
		lab._reset(index)
		check(not lab.launch.disabled,"Valid encounter")
		lab._start()
		lab.battle._process(0.5)
		check(lab.battle.battle.state.tick >= 30,"Combat advances")
		lab.battle.open_menu.emit()
	lab.fight_picker.select(0)
	lab._reset()
	lab._remove()
	lab._add(0)
	lab._add(1)
	lab._drop(Vector2.ZERO,Vector2i(0,2),0,0)
	var member: Dictionary = lab.setup.teams[0][0]
	check(member.id == "Warrior","Drag formation")
	lab.inspector.get_node("hp").value = 35
	lab.inspector.get_node("energy").value = 20
	lab.inspector.get_node("adrenaline").value = 2
	lab.inspector.get_node("Strength").value = 4
	lab.inspector.get_node("level").value = 3
	for key in ["invincible","unlimited","instant"]:
		lab.inspector.get_node(key).button_pressed = true
	lab.setup.arena = "ruins"
	lab.preset_name.text = "Custom"
	lab._save_preset()
	lab.presets = lab.Store.read(lab.preset_path)
	lab._reset()
	lab._load_preset(1)
	check(lab.setup.arena == "ruins" and lab.setup.teams[1].size() == 2,"Preset restored")
	var invalid = lab.setup.serialize()
	invalid.teams[0][0].id = "missing"
	check(not lab.setup.restore(invalid),"Reject missing templates")
	await _capture("custom")
	lab.launch.pressed.emit()
	var scene = lab.battle
	var hero: CombatantState = scene.battle.state.units[0]
	var hp := hero.health
	check(hp == ceili(hero.max_health*0.35) and hero.adrenaline == 2 and hero.energy == hero.max_energy*0.2,"Opening resources")
	check(hero.definition.ranks.get("Strength") == 4 and hero.max_health > 190,"Level and rank")
	check(hero.invincible and hero.unlimited_resources and hero.no_cooldowns,"Overrides")
	check(scene.get_node("BattleView/Arena").level.id == &"ruins","Arena")
	var foe: CombatantState = scene.battle.state.units[3]
	var context := EffectContext.new(0,foe,hero,foe.definition.basic_attack,[])
	context.hit(10000,0,&"")
	context.periodic_hit(StatusInstance.new(preload("res://content/statuses/poison.tres"),foe.id,999,5,1))
	check(hero.health == hp,"Immune to a lethal hit")
	var slot := hero.loadout.slots[0]
	check(hero.pay(slot.definition) and hero.adrenaline == 2,"Free activation")
	hero.end_action(true,ActiveAction.new(slot,3,0,1.0))
	check(slot.remaining == 0,"No cooldown")
	scene._process(2)
	await _capture("battle")
	scene.restart()
	check(scene.battle.state.tick == 0 and scene.battle.state.units[0].health == hp,"Restart restores settings")
	scene.edit_party.emit()
	check(lab.editor.visible and not lab.battle,"Return to setup")
	lab.closed.emit()
	check(main.setup.serialize() == original and main.screen.has_node("Buttons/BattleSandbox"),"Practice save unchanged")
	await process_frame
	print("Sandbox failures = ",failures)
	quit(1 if failures else 0)
