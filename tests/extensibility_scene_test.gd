extends SceneTree

var failures := 0
var checks := 0
const ENCOUNTER = preload("res://tests/fixtures/extension_encounter.tres")
const FROST = preload("res://tests/fixtures/frostfang.tres")
const SPEAR = preload("res://tests/fixtures/training_spear.tres")

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", message)

func _run() -> void:
	var scene = load("res://app/battle.tscn").instantiate()
	scene.encounter = ENCOUNTER
	root.add_child(scene)
	scene.set_process(false)
	await process_frame
	var view = scene.get_node("BattleView")
	var field = view.get_node("Field")
	check(view.cards[1].actor.weapon == SPEAR, "fixture weapon renders through the existing actor")
	check(field.styles[1].has(FROST.id), "fixture skill visual is looked up by definition ID")
	scene.battle.advance(0.6)
	view.refresh(scene.battle.events)
	var card = view.cards[0]
	var badge = card.status_icons[0]
	check(badge.visible and badge.accessibility_name == "Frostbite", "new status appears without status-specific UI code")
	check(badge.visual == field.styles[1][FROST.id], "status uses the casting unit's skill icon")
	check(badge.fraction > 0 and badge.fraction <= 1, "timed effects have an active outline")
	var named := false
	for event in scene.battle.events:
		if event.kind == BattleEvent.APPLY_STACK:
			named = view._description(event).contains("Frostbite")
	check(named, "new status uses its own display name in the log")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/extension-proof.png")
	var poison := preload("res://content/statuses/poison.tres")
	var ward := preload("res://content/statuses/sacred_ward.tres")
	var unit: CombatantState = card.unit
	unit.apply_status(poison,1,3,5.0)
	var short_stack := unit.apply_status(poison,1,2,2.0).instance
	short_stack.skill_id = FROST.id
	short_stack.remaining = BattleState.HZ
	var effect := unit.apply_status(ward,0,1,4.0).instance
	effect.remaining = BattleState.HZ
	unit.apply_status(preload("res://content/statuses/mark.tres"),1)
	view.refresh(scene.battle.events)
	var icons = card.status_icons
	check(icons[1].visual.icon == &"skull" and icons[1].stacks == 2, "poison shares one symbol across sources")
	check(icons[1].fraction == 0.5, "stack countdown tracks next expiry")
	check(icons[2].fraction == 0.25, "duration override sets the full perimeter")
	check(icons[3].fraction == 1 and icons[3].visible, "Mark starts with a full countdown")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/status-proof.png")
	var motion := InputEventMouseMotion.new()
	motion.position = icons[1].get_global_transform().origin
	motion.global_position = motion.position
	root.push_input(motion,true)
	await create_timer(0.35).timeout
	var tips = scene.tips
	check(tips.shown.get("title") == "Poison", "hovering a status reveals its name")
	check(tips.shown.get("body","").contains("5 damage"), "tooltip sums different stack strengths")
	var preview = tips.preview
	if preview:
		check(preview.get_node("%Timer").text == "Next stack expires in 1.0s", "next expiry is labeled")
		short_stack.remaining = BattleState.ticks(0.5)
		view.refresh(scene.battle.events)
		await process_frame
		await process_frame
		check(tips.preview == preview and preview.get_node("%Timer").text.ends_with("0.5s"), "live timer updates in place")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/status-tooltip.png")
	unit.remove_instance(short_stack)
	unit.apply_status(ward,0,1,6.0)
	view.refresh(scene.battle.events)
	check(icons[1].stacks == 1 and icons[1].fraction == 1, "remaining stack uses its own timer")
	check(icons[2].fraction == 1, "refresh restores the full outline")
	unit.remove_status(poison.id)
	view.refresh(scene.battle.events)
	check(icons[1].accessibility_name == ward.title and not icons[3].visible, "removal collapses the icon row")
	await create_timer(0.45).timeout
	check(tips.shown.get("title") != "Poison", "removed status cannot leave a stale tooltip")
	unit.clear_temporary()
	var ailments := [poison,preload("res://content/statuses/bleed.tres"),preload("res://content/statuses/burn.tres"),
		preload("res://content/statuses/blind.tres"),preload("res://content/statuses/freeze.tres")]
	for i in ailments.size():
		var instance := unit.apply_status(ailments[i],1,[3,2,7,0,0][i]).instance
		instance.remaining = BattleState.ticks(ailments[i].duration * (i+1) / 6.0)
	unit.apply_status(ailments[3],1)
	unit.apply_status(ailments[4],1)
	view.refresh(scene.battle.events)
	for i in ailments.size():
		check(icons[i].visible and icons[i].visual.icon == ailments[i].icon,"shared ailment icon " + ailments[i].title)
	for i in [3,4]:
		motion.position = icons[i].get_global_transform().origin
		motion.global_position = motion.position
		root.push_input(motion,true)
		await create_timer(0.55).timeout
		check(tips.shown.get("title") == ailments[i].title and tips.shown.get("body","").contains("43.75%" if i == 3 else "36%"),"compounded tooltip " + ailments[i].title)
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/ailments.png")
	scene.queue_free()
	await process_frame

	var encounter := ENCOUNTER.duplicate() as EncounterDefinition
	var hero := encounter.party[0].duplicate() as CombatantDefinition
	hero.priorities = []
	hero.copy_ids = []
	for i in 8:
		var rule := SkillRule.new()
		rule.skill = FROST
		hero.priorities.append(rule)
		hero.copy_ids.append(StringName("copy_%d" % i))
	encounter.party = [hero]
	encounter.loadout = LoadoutPolicy.new()
	encounter.loadout.active_slots = 8
	scene = load("res://app/battle.tscn").instantiate()
	scene.encounter = encounter
	root.add_child(scene)
	scene.set_process(false)
	await process_frame
	var orders = scene.get_node("BattleView/Orders")
	check(orders.controls.size() == 8 and orders.controls[7].visible, "command controls follow the loadout policy")
	orders.choose(7)
	orders.click_unit(1)
	scene.battle.step()
	check(scene.battle.state.units[0].action.slot == scene.battle.state.units[0].loadout.slots[7], "eighth control routes the actual equipped binding")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/extension-eight-slots.png")
	scene.queue_free()
	await process_frame
	print("Extension scene checks = ", checks, ", failures = ", failures)
	quit(1 if failures else 0)
