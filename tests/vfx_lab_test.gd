extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",reason)


func _filters(lab) -> void:
	var fireball := preload("res://content/skills/fireball.tres")
	var drain := preload("res://content/skills/life_drain.tres")
	var tick: int = lab.state.tick
	lab.effect_filter.select(lab.EFFECTS.find("Projectile"))
	lab.effect_filter.item_selected.emit(lab.effect_filter.selected)
	check(lab.skills.has(fireball) and lab.skills.size() < lab.CATALOG.skills.size(),"Projectile subset")
	check(lab.action.skill == fireball and lab.state.tick == tick and lab.paused,"Filter preserves paused preview")
	lab._cycle(1)
	check(lab.action.skill != fireball and lab.skills.has(lab.action.skill),"Next filtered skill")
	lab._cycle(-1)
	lab.target_filter.select(4)
	lab.timing_filter.select(2)
	lab.profession_filter.select(lab.CATALOG.professions.find(fireball.profession)+3)
	lab.search.text = "FLAME"
	lab._filter()
	check(lab.skills.has(fireball) and lab.action.skill == fireball,"Combined filters and motif")
	lab.search.grab_focus()
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	lab._input(key)
	check(not lab.paused,"Typing does not toggle pause")
	lab.search.release_focus()
	lab.search.text = "no such skill"
	lab._filter()
	lab._process(5)
	check(lab.skills.is_empty() and lab.empty.visible and not lab.bar.visible,"Empty result")
	lab._clear_filters()
	check(lab.skills.size() == lab.CATALOG.skills.size() and lab.skill_picker.text == "Fireball","Clear filters")
	for category in lab.EFFECTS:
		lab.effect_filter.select(lab.EFFECTS.find(category))
		lab._filter()
		check(not lab.skills.is_empty(),"Examples for "+category)
		if category in ["Healing","Damage"]:
			check(lab.skills.has(drain),"Multi-effect skill in "+category)
		if category == "Status":
			check(lab.skills.has(preload("res://content/skills/venom_strike.tres")),"Nested status")
	lab._clear_filters()
	lab.skill_picker.select(lab.skills.find(fireball))
	lab._play()


func _auto_cycle(lab) -> void:
	lab.loop.button_pressed = false
	lab.skill_picker.select(1)
	lab._play()
	lab.auto_cycle.button_pressed = true
	lab._impact()
	lab._process(10)
	check(lab.skill_picker.selected == 1 and lab.paused,"Pause holds the current cycle position")
	lab._pause()
	lab._process(0.5)
	check(lab.skill_picker.selected == 1,"Allow the impact to finish")
	for i in lab.skills.size():
		check(lab.action.skill == lab.skills[(i+1)%lab.skills.size()] and not lab.paused,"Visit each filtered skill once")
		lab._process(10)
	check(lab.paused and lab.skill_picker.selected == 0,"Stop after one full pass from the middle")
	lab.loop.button_pressed = true
	lab._pause()
	for i in lab.skills.size():
		lab._process(10)
	check(not lab.paused and lab.skill_picker.selected == 0,"Repeat filtered list")
	lab.search.text = "Fireball"
	lab._filter()
	lab._process(10)
	check(lab.skills.size() == 1 and lab.state.tick == 0 and not lab.paused,"Loop a single match")
	lab.search.text = "no matches"
	lab._filter()
	lab._process(10)
	check(lab.skills.is_empty() and lab.empty.visible,"Suspend auto-cycle without matches")
	lab._clear_filters()
	lab._process(10)
	check(lab.skill_picker.selected == lab.cycle_start+1,"Continue with updated filters")
	lab.auto_cycle.button_pressed = false
	var current = lab.action.skill
	lab._process(10)
	check(lab.action.skill == current,"Return to single-skill loop")
	lab.skill_picker.select(lab.skills.find(preload("res://content/skills/fireball.tres")))
	lab._play()


func _sounds(lab) -> void:
	var feedback := root.get_node("Feedback")
	var heard := []
	var record := func(cue): heard.append(String(cue))
	feedback.played.connect(record)
	var fireball: int = lab.skill_picker.selected
	lab._play()
	check(heard.is_empty() and lab.view.charge_progress >= 0.,"Fireball starts charging without releasing")
	feedback.stop_combat() # Clear the audio cooldown so it cannot hide duplicate events.
	lab._step()
	lab._process(2)
	check(heard.is_empty() and lab.view.charge_progress > 0.,"Stepping and pausing preserve the cast")
	lab._impact()
	feedback.stop_combat()
	lab._step()
	lab._refresh()
	check(heard == ["cast"] and lab.view.charge_progress < 0. and lab.field.pulses.size() == 1,"Single impact")
	lab._impact()
	check(heard == ["cast","cast"],"Jump directly to another impact")
	heard.clear()
	lab.mode.select(lab.Mode.TRIPLE)
	lab._play()
	lab._impact()
	check(heard == ["cast"] and lab.field.pulses.size() == 3,"Shared sound for simultaneous hits")
	lab.mode.select(lab.Mode.SINGLE)
	heard.clear()
	lab._play()
	EffectContext.new(0,lab.state.units[0],lab.state.units[1],lab.action.skill,[]).apply_status(preload("res://content/statuses/guard.tres"),12)
	lab._impact()
	check(heard == ["cast","block"],"Guard replaces hit sound")
	for skill in [preload("res://content/skills/heal.tres"),preload("res://content/skills/interrupt.tres"),preload("res://content/skills/brace.tres")]:
		heard.clear()
		lab.skill_picker.select(lab.skills.find(skill))
		lab._play()
		if not lab.resolved:
			lab._impact()
		match skill.id:
			&"heal": check(heard == ["cast","heal"],"Successful heal")
			&"interrupt": check(heard == ["interrupt"],"Disrupting Shot")
			&"brace": check(heard.is_empty(),"Silent instant status")
	heard.clear()
	lab.skill_picker.select(fireball)
	lab._play()
	lab._process(10)
	check(heard == ["cast"] and lab.view.charge_progress >= 0.,"Loop starts a new cast")
	heard.clear()
	lab.timing_filter.select(2)
	lab._filter()
	lab.auto_cycle.button_pressed = true
	lab._process(10)
	check(lab.action.skill.id != &"fireball" and heard == ["cast"] and lab.view.charge_progress >= 0.,"Cycle from impact to next spell")
	feedback.played.disconnect(record)
	lab.auto_cycle.button_pressed = false
	lab._clear_filters()
	lab.skill_picker.select(fireball)
	lab._play()


func _check_impact(lab, skill: SkillDefinition) -> void:
	var phases: Array = lab.field.pulses.map(func(p): return p.profile)
	var primary := SkillVisual.for_skill(skill,lab.state.units[0].definition).impact
	var recipients := {}
	for pulse in lab.field.pulses:
		if pulse.profile != primary: continue
		check(not recipients.has(pulse.event.target_id),"One impact per recipient for "+skill.title)
		recipients[pulse.event.target_id] = true
	check(not recipients.is_empty(),"Primary impact for "+skill.title)
	var ticks := BattleState.ticks(primary.seconds)
	check(primary.lifetime(ticks) == ticks,"Bounded tail for "+skill.title)
	if skill.follows_weapon:
		check(primary == lab.state.units[0].definition.equipment.visual.impact,"Equipped weapon for "+skill.title)
	else:
		# These older abilities intentionally share another ability's presentation.
		const SHARED := {
			&"apply_bandage":&"life_flask", &"endure_pain":&"lions_fortitude",
			&"battle_rage":&"berserkers_fury", &"flurry":&"berserkers_fury",
			&"gladiators_defense":&"iron_resolve", &"monkeys_agility":&"hunters_fury",
			&"tigers_reflexes":&"hunters_fury"
		}
		check(primary == load("res://content/vfx/impact/%s.tres"%SHARED.get(skill.id,skill.id)),"Expected impact for "+skill.title)
	if skill.id == &"fear_no_evil":
		var cleanses := 0
		for pulse in lab.field.pulses:
			if pulse.event.kind == BattleEvent.CLEANSE and pulse.profile != primary: cleanses += 1
		check(cleanses > 0,"cleanse has its own chain-breaking cue")
	if skill.id in [&"life_drain",&"replenishing_strike"]:
		var recovery := "drain_recovery" if skill.id == &"life_drain" else "replenishing_strike"
		var cue := load("res://content/vfx/impact/%s.tres"%recovery)
		check(phases.count(cue) == 1 and lab.field.pulses.any(func(p):
			return p.profile == cue and p.event.kind == BattleEvent.HEAL and p.event.target_id == 0
		),"Caster recovery for "+skill.title)


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	var original = main.setup.serialize()
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/VfxLab").pressed.emit()
	var lab = main.screen
	_sounds(lab)
	lab._impact()
	lab._step()
	lab._process(2)
	check(lab.state.tick == lab.action.due+1 and lab.field.pulses.size() > 0,"Paused at impact + 1")
	_filters(lab)
	lab.effect_filter.select(lab.EFFECTS.find("Projectile"))
	lab._filter()
	_auto_cycle(lab)
	lab.effect_filter.select(lab.EFFECTS.find("Projectile"))
	lab._filter()
	lab.auto_cycle.button_pressed = true
	lab._impact()
	lab._step()
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/vfx-lab.png")
	lab.auto_cycle.button_pressed = false
	lab._clear_filters()
	lab.mode.select(lab.Mode.TRIPLE)
	lab._play()
	lab._process((lab.action.due-5.0)/BattleState.HZ)
	check(lab.field.shots.size() == 3,"Three projectiles")
	lab._impact()
	check(lab.field.pulses.size() == 3,"Three impacts")
	lab.field.effect_scale = 1.5
	for i in lab.levels.size():
		lab.level_picker.select(i)
		lab.level_picker.item_selected.emit(i)
		lab._impact()
		check(lab.arena.level == lab.levels[i] and lab.field.pulses.size() == 3,"Switch arena")
		await process_frame
	lab.flash.button_pressed = false
	lab.numbers.button_pressed = false
	lab.field.light_strength = 0
	lab._refresh()
	check(lab.field.lit == 0 and lab.view.cards[1].actor.modulate == Color.WHITE and not lab.view.cards[1].show_numbers,"Independent feedback controls")
	for mode in [lab.Mode.ENEMY_DEATH,lab.Mode.HERO_DEATH]:
		lab.mode.select(mode)
		lab._play()
		lab._impact()
		check(lab.state.units[1 if mode == lab.Mode.ENEMY_DEATH else 0].health == 0,"Defeat")
	lab.mode.select(lab.Mode.SINGLE)
	for i in lab.skills.size():
		lab.skill_picker.select(i)
		lab._play()
		lab._impact()
		check(lab.resolved and lab.state.units[0].action == null,"Resolved "+lab.skills[i].title)
		check(not lab.field.pulses.is_empty(),"Visible contact for "+lab.skills[i].title)
		_check_impact(lab,lab.skills[i])
		if lab.skills[i].id == &"heal":
			check(lab.view.cards[1].popups[0].text.begins_with("+"),"Healing popup")
		if lab.skills[i].id == &"mark":
			check(lab.state.units[1].statuses.size() > 0,"Status applied")
	lab.loop.button_pressed = false
	lab._pause()
	lab._process(10)
	check(lab.paused and lab.field.pulses.is_empty(),"Stop after effects expire")
	lab.loop.button_pressed = true
	lab._play()
	lab._process(10)
	check(lab.state.tick == 0 and not lab.paused,"Loop")
	lab.mode.select(lab.Mode.SIMULATION)
	lab.loop.button_pressed = false
	for i in lab.skills.size():
		lab.skill_picker.select(i)
		lab._play()
		lab._impact()
		var skill: SkillDefinition = lab.skills[i]
		check(lab.resolved and lab.events.any(func(e): return e.kind == BattleEvent.START and e.activation_id > 0),"Real activation " + skill.title)
		check(lab.events.any(func(e): return e.kind != BattleEvent.START and e.applied),"Real outcome " + skill.title)
		if skill.id == &"hammerfall": check(lab.events.any(func(e): return e.kind == BattleEvent.INTERRUPT),"Hammerfall interrupt")
		if skill.id == &"iron_resolve": check(lab.state.units[0].has_status(&"iron_resolve"),"Self stance")
		_check_impact(lab,skill)
		if skill.id == &"life_flask":
			check(lab.field.pulses.size() == 1 and lab.field.pulses[0].profile == preload("res://content/vfx/impact/life_flask.tres"),"Initial flask splash")
			for second in 8:
				lab.elapsed += BattleState.HZ
				lab._refresh()
				check(lab.field.pulses.size() == 1 and lab.field.pulses[0].profile == preload("res://content/vfx/impact/flask_tick.tres"),"Only a glint on flask tick %d"%(second+1))
			check(lab.events.any(func(e): return e.kind == BattleEvent.HEAL and e.amount > 0),"Real status clock")
	print("Previewed ",lab.skills.size()," skills in both modes")
	lab.closed.emit()
	check(main.screen.has_node("Buttons/ToolScroll/List/VfxLab") and main.setup.serialize() == original,"Safe return to menu")
	await process_frame
	quit(1 if failed else 0)
