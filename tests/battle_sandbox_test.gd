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


func _improvements(lab) -> void:
	lab._select(0,2)
	lab.inspector.get_node("Promote1").pressed.emit()
	check(lab.setup.teams[0][2].skills[0] == "purify","Promote skill")
	lab.inspector.get_node("hp").value = 75
	var party: Array = lab.setup.teams[0].duplicate(true)
	lab.fight_picker.select(1)
	lab.fight_picker.item_selected.emit(1)
	check(lab.setup.teams[0] == party and lab.selected == 2,"Encounter change keeps custom party")
	lab._select(1,0)
	lab.inspector.get_node("Duplicate").pressed.emit()
	var roster: Array = lab.setup.teams[1]
	check(roster[0] == roster.back() and lab.selected == roster.size()-1,"Duplicate unit")
	roster.back().skills[0] = "heal"
	check(roster[0].skills[0] != "heal","Independent duplicate")
	lab._reset(0)
	var before: Dictionary = lab.setup.serialize()
	lab.quick.pressed.emit()
	while lab.report.is_processing():
		lab.report._process(0)
	var first: Dictionary = lab.last_test
	check(first.outcome != "Time limit" and first.dps > 0,"Quick result")
	check(lab.setup.serialize() == before,"Quick test isolated")
	lab.report.closed.emit(true)
	lab.battle.battle.advance(120)
	check(lab.battle.battle.state.outcome == first.outcome and lab.battle.battle.state.tick == roundi(first.seconds*BattleState.HZ),"Match live outcome and tick")
	lab.battle.edit_party.emit()
	lab._quick_test()
	lab._close_report()
	check(lab.last_test == first,"Cancel preserves result")
	lab._change_enemies(1)
	lab._quick_test()
	while lab.report.is_processing():
		lab.report._process(0)
	check(lab.report.previous == first,"Comparison")
	check(lab.report._changes(first.configuration).contains("Enemy 1"),"Changed formation summary")
	var alternate: Dictionary = lab.last_test.configuration.duplicate(true)
	alternate.teams[0][0].skills[0] = ""
	check(lab.report._changes(alternate).contains("Party 1   skill priority"),"Identify loadout changes")
	await _capture("comparison")
	lab._close_report()
	lab._reset(0)
	for team in lab.setup.teams:
		for member in team:
			member.invincible = true
	lab._quick_test()
	while lab.report.is_processing():
		lab.report._process(0)
	check(lab.last_test.outcome == "Time limit" and lab.last_test.seconds == 120,"Bounded stalemate")
	lab._close_report()
	lab._reset(0)


func _nine_vs_nine(lab) -> void:
	lab._reset(0)
	lab._change_enemies(3)
	for i in 6:
		lab._select(0,i)
		lab.inspector.get_node("Duplicate").pressed.emit()
	lab._add(0)
	check(lab.setup.teams[0].size() == 9 and lab.board.get_node("Add0").disabled,"Party cap")
	check(lab.inspector.get_node("Duplicate").disabled,"No duplicate beyond ninth slot")
	lab._drop(Vector2.ZERO,Vector2i(0,0),0,8)
	check(lab.setup.teams[0][8].id == "Warrior","Move to ninth slot")
	var saved: Dictionary = lab.setup.serialize()
	lab._remove()
	lab._add(0)
	check(lab.setup.restore(JSON.parse_string(JSON.stringify(saved))),"Nine-member preset round trip")
	saved.teams[0].append(saved.teams[0][0])
	check(not lab.setup.restore(saved),"Reject tenth member")
	lab._select(0,8)
	lab.fight_picker.select(3)
	await _capture("nine")
	lab._quick_test()
	while lab.report.is_processing():
		lab.report._process(0)
	check(lab.report.metrics.heroes.size() == 9,"Quick test reports nine heroes")
	await _capture("nine-report")
	lab.report.closed.emit(true)
	var scene = lab.battle
	var view = scene.get_node("BattleView")
	check(view.cards.size() == 18,"Full battlefield")
	var anchors := {}
	for card in view.cards:
		anchors[card.anchor] = true
	check(anchors.size() == 18,"Distinct battlefield positions")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_F9
	scene._input(event)
	check(scene.orders.hero.id == 8,"Ninth hero selection")
	scene._process(0.5)
	await _capture("nine-battle")
	scene._process(120)
	check(scene.battle.state.outcome == lab.last_test.outcome,"Live and quick results agree")
	await _capture("nine-final")
	scene.restart()
	check(scene.battle.state.party_size == 9,"Restart nine-member party")
	scene.edit_party.emit()
	lab.fight_picker.select(0)
	lab._reset(0)


func _history(setup, fps: int) -> Array:
	var sim := BattleSimulation.new(setup.snapshot(), PriorityAI.new())
	setup.apply(sim.state)
	for frame in fps * 120:
		sim.advance(1.0 / fps)
		if sim.state.outcome: break
	var rows := [sim.state.tick,sim.state.outcome]
	for event in sim.events:
		rows.append([event.values(),event.skill_id,event.source_skill_id,event.mitigations,event.missed,event.overkill])
	for unit in sim.state.units:
		rows.append([unit.health,unit.energy,unit.adrenaline,unit.block_rng.state,unit.hit_rng.state])
		for slot in unit.loadout.slots: rows.append(slot.work_remaining)
		for status in unit.statuses: rows.append(status.snapshot(str(status.source_id)))
	return rows

func _examples(lab) -> void:
	lab._preset_list()
	for i in lab.setup.DEMOS.size():
		lab._load_preset(i+1)
		check(not lab.launch.disabled and lab.setup.teams[0][0].skills[0].begins_with("sandbox_"),"Built-in example loaded")
		check(_history(lab.setup,24) == _history(lab.setup,144),"Example events, timers and final state agree at 24 and 144 FPS")
		lab._quick_test()
		while lab.report.is_processing(): lab.report._process(0)
		var result: Dictionary = lab.last_test
		lab.report.closed.emit(true)
		var sim: BattleSimulation = lab.battle.battle
		sim.advance(120)
		check(result.outcome == sim.state.outcome and roundi(result.seconds*60) == sim.state.tick,"Example quick and live outcomes agree")
		if i == 0:
			check(sim.events.filter(func(e): return e.kind == BattleEvent.HIT and e.skill_id == &"fireball" and e.amount == 30).size() >= 3,"Live empowered Fireball")
		else:
			check(sim.events.filter(func(e): return e.kind == BattleEvent.CONSUME).size() >= 3,"Live prepared attacks")
		lab.battle.edit_party.emit()
	lab._reset(0)


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	var original = main.setup.serialize()
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/BattleSandbox").pressed.emit()
	var lab = main.screen
	lab.preset_path = "res://.godot/sandbox-test.json"
	lab.presets = {}
	await process_frame
	await _capture("setup")
	_examples(lab)
	await _improvements(lab)
	await _nine_vs_nine(lab)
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
	check(hero.commit(ActionRules.preview(hero,slot)) and hero.adrenaline == 2,"Free activation")
	hero.end_action(true,ActiveAction.new(slot,3,0,1.0))
	check(slot.remaining == 0,"No cooldown")
	scene._process(2)
	await _capture("battle")
	scene.restart()
	check(scene.battle.state.tick == 0 and scene.battle.state.units[0].health == hp,"Restart restores settings")
	scene.edit_party.emit()
	check(lab.editor.visible and not lab.battle,"Return to setup")
	lab.closed.emit()
	check(main.setup.serialize() == original and main.screen.has_node("Buttons/ToolScroll/List/BattleSandbox"),"Practice save unchanged")
	await process_frame
	print("Sandbox failures = ",failures)
	quit(1 if failures else 0)
