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
	var labels = view.cards[0]._status_labels()
	check(not labels.is_empty() and labels[0].contains("Frostbite"), "new status appears without status-specific UI code")
	var named := false
	for event in scene.battle.events:
		if event.kind == BattleEvent.APPLY_STACK:
			named = view._description(event).contains("Frostbite")
	check(named, "new status uses its own display name in the log")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/extension-proof.png")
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
