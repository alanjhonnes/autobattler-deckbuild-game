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
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/" + id + ".png")


func test_arena(view) -> void:
	var arena = view.get_node("Arena")
	for hostile in [false,true]:
		for ranks in [[0], [0,1], [0,1,2], [0,0,0], [1,1,1], [2,2,2]]:
			var points: Array[Vector2] = arena.side(ranks,hostile)
			for i in points.size():
				var p := points[i]
				check(p.y >= 380 and p.y <= 510,"feet on the quay")
				check(p.x >= 90 and p.x <= 1190 and (p.x > 640) == hostile,"stay on own side")
				for j in i:
					check(absf(p.x-points[j].x) >= 180,"separate labels and popups")
					if ranks[i] == ranks[j]:
						check(p.y != points[j].y,"stagger shared rank")
					else:
						check(absf(p.x-640) > absf(points[j].x-640),"front faces opponent")
	var original: Vector2 = view.cards[0].actor.global_position
	var initial_size: float = arena.camera.size
	view.travel(0.5)
	var moved: Vector2 = view.cards[0].actor.global_position
	check(moved.x > original.x and view.cards[0].is_unit_at(moved-Vector2(0,60)),"moving actor clickable")
	check(view.state.tick == 0 and is_equal_approx(arena.camera.size,initial_size),"travel leaves combat and lens fixed")
	view.travel(1.0)
	check(view.cards[0].actor.global_position == original,"travel settles on projected foot")


func test_display_resize() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(1920,1080)
	root.add_child(port)
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	port.add_child(main)
	main.setup.encounter_index = 1
	main.start_battle()
	var scene = main.screen
	scene.set_process(false)
	scene._process(.32)
	scene._pause()
	var view = scene.get_node("BattleView")
	var arena = view.get_node("Arena")
	var tick: int = view.state.tick
	for dims in [Vector2i(1920,1080), Vector2i(2560,1080), Vector2i(1920,1200), Vector2i(1920,1080)]:
		if dims.x == 2560:
			scene.get_node("Controls/Menu").pressed.emit()
		port.size = dims
		await process_frame
		if main.suspended:
			main.screen.get_node("Buttons/Resume").pressed.emit()
		await process_frame
		var field := Vector2i(dims.x,950 if dims.y == 1200 else 840)
		check(main.screen == scene and scene.paused and view.state.tick == tick,"resize preserves paused battle")
		check(view.size == Vector2(dims) and arena.size == Vector2(field),"battle fills resized display")
		check(arena.get_node("Stage").size == field and arena.foreground.size == field,"matching render layers")
		var panel = view.get_node("Performance")
		var left: Rect2 = panel.dps_tab.get_global_rect()
		var middle: Rect2 = panel.log_tab.get_global_rect()
		var right: Rect2 = panel.unit_tab.get_global_rect()
		check(is_equal_approx(left.position.x+right.end.x,float(dims.x)),"tab row centered on resize")
		check(left.end.x < middle.position.x and middle.end.x < right.position.x,"tabs ordered horizontally")
		for tab in [left,middle,right]:
			var overlap: float = (tab.end.y-panel.global_position.y)/panel.scale.y
			check(overlap > 0 and overlap <= 8,"tabs slightly overlap the panel")
		for card in view.cards:
			var foot: Vector2 = card.actor.global_position
			check(foot.distance_to(card.get_node("Overlay").global_position) < .01,"label follows resized actor")
			check(card.is_unit_at(foot-Vector2(0,55)),"resized actor clickable")
			check(view.get_global_rect().encloses(card.get_global_rect()),"card within display")
	port.queue_free()
	await process_frame


func test_presentation_parity(scene) -> void:
	for fight in ["mark_and_execute", "bombardier", "burrowers", "shield_wall"]:
		scene.encounter = load("res://content/encounters/" + fight + ".tres")
		scene.restart()
		var baseline := BattleSimulation.new(scene.encounter, PriorityAI.new())
		baseline.advance(90.0)
		scene._process(90.0)
		var shown: BattleSimulation = scene.battle
		check(shown.state.outcome == baseline.state.outcome, fight + " same outcome")
		check(shown.events.size() == baseline.events.size(), fight + " same event count")
		for i in mini(shown.events.size(), baseline.events.size()):
			if shown.events[i].values() != baseline.events[i].values():
				check(false, fight + " presentation changed event " + str(i))
				break


func test_finish(scene,view) -> void:
	var wins := []
	var heard := []
	var record := func(key): heard.append(key)
	var reveal := func(seconds): wins.append(seconds)
	scene.result_ready.connect(reveal)
	root.get_node("Feedback").played.connect(record)
	scene.route.assign([scene.encounter])
	for speed in [1,2]:
		for boss in [false,true]:
			scene.session.boss_finale = boss
			scene.restart()
			scene.set_speed(speed)
			heard.clear()
			wins.clear()
			for i in 3000:
				scene._process(1./60./speed)
				if scene.battle.state.outcome:
					break
			var duration: float = (.8 if speed==2 else 1.2) if boss else (.18 if speed==2 else .35)
			check(absf(scene.finish_left-duration)<.017 and not view.get_node("Result").visible,"impact before recap")
			view.refresh(scene.battle.events)
			check(heard.count("boss_hit" if boss else "finish")==1,"single finishing blow")
			scene._process(scene.finish_left-.01)
			check(wins.is_empty(),"reward still hidden")
			scene._process(.011)
			check(wins.size()==1 and view.get_node("Result").visible,"one result reveal")
			check(is_equal_approx(wins[0],0. if boss else duration),"recap only deducts regular finish")
	wins.clear()
	scene.restart()
	while not scene.battle.state.outcome:
		scene._process(.05)
	var skip := InputEventAction.new()
	skip.action = "ui_accept"
	skip.pressed = true
	scene._input(skip)
	scene._process(2.)
	check(wins.size()==1 and scene.finish_left==0. and scene.stage==0,"skip reveals the result exactly once")
	scene.result_ready.disconnect(reveal)
	root.get_node("Feedback").played.disconnect(record)
	scene.session.boss_finale = false
	scene.route.clear()
	scene.set_speed(1)
	scene.restart()

func test_route(scene,view) -> void:
	var setup := preload("res://party/party_setup.gd").new(load("res://content/encounters/mark_and_execute.tres"))
	scene.route = setup.route(3,true)
	scene.restart()
	scene.orders.select_hero(2)
	var opener := BattleSimulation.new(scene.route[0], PriorityAI.new())
	opener.advance(90)
	var victory_time := opener.state.tick / float(BattleState.HZ)
	scene._process(victory_time + 0.5)
	check(scene.stage == 0 and scene.recap_left > 0 and scene.can_resume(),"win enters recap")
	var countdown: float = scene.recap_left
	scene.continue_button.mouse_entered.emit()
	scene._process(10)
	check(scene.stage == 0 and scene.recap_left == countdown,"hover holds the recap timer")
	scene.continue_button.mouse_exited.emit()
	var cleared: BattleState = view.state
	var poison := cleared.units[0].apply_status(preload("res://content/statuses/poison.tres"),cleared.party_size,1,1).instance
	poison.elapsed = 59
	poison.remaining = 1
	await capture("route_clear")
	scene.pause_button.pressed.emit()
	scene._process(10)
	check(scene.stage == 0,"recap paused")
	scene.pause_button.pressed.emit()
	scene._process(2.5)
	check(scene.stage == 1 and view.walking and view.state.tick == 0,"advancing to raid")
	check(scene.orders.hero.id == 2 and view.cards.size() == 6,"party selection and enemy spawn")
	check(view.get_node("Performance").metrics.team.damage == 0,"fresh encounter metrics")
	check(cleared.units.any(func(unit): return not unit.hostile and unit.health < unit.definition.max_health) and cleared.units.any(func(unit): return not unit.hostile and unit.energy < unit.definition.max_energy),"fight spent resources")
	for i in cleared.party_size:
		var before := cleared.units[i]
		var after: CombatantState = view.state.units[i]
		check(after.health == before.health and after.energy == before.energy and after.adrenaline == before.adrenaline,"resources carry through walk")
		for j in before.loadout.slots.size():
			check(after.loadout.slots[j].remaining == before.loadout.slots[j].remaining,"cooldowns carry through walk")
		check(after.action == null and after.pending == null and after.statuses.size()==before.statuses.size(),"clear orders and carry effects")
	var carried: StatusInstance = view.state.units[0].statuses.back()
	check(carried.definition.id==&"Poison" and carried.remaining==1,"poison survives the walk")
	var remaining: float = scene.walk_left
	scene._pause()
	scene._process(5)
	check(scene.walk_left == remaining,"walk paused")
	scene._pause()
	await capture("route_walk")
	scene._focus(4)
	# Carryover is verified above. Make Heal available for the travel-order check.
	view.state.units[2].loadout.slots[0].remaining = 0
	scene._request(2,0,0)
	scene._process(remaining + 0.25)
	check(view.state.focus_id == 4 and view.state.tick == BattleState.ticks(0.25) and not view.walking,"travel time excluded")
	check(carried.remaining==0 and carried not in view.state.units[0].statuses and poison.remaining==1,"prior enemy poison ticks and expires in combat")
	check(view.state.units[2].action.skill.id == &"heal","travel order enters combat")
	await capture("route_raid")
	scene._process(90.0)
	check(scene.stage == 2 and not view.state.outcome.is_empty() and not scene.can_resume(),"complete all fights")
	check(view.state.title == "Burrower swarm" and view.state.focus_id == -1,"last wave")
	await capture("route_finish")
	scene.restart()
	scene.set_speed(2)
	scene._process((victory_time + 3.5) / 2.0)
	check(view.walking and scene.stage == 1,"accelerated transition")
	scene.restart()
	check(not view.walking and scene.stage == 0 and view.cards.size() == 4,"restart from walk")
	for i in view.state.party_size:
		var member: CombatantState = view.state.units[i]
		check(member.health == member.definition.max_health and member.energy == member.definition.max_energy and member.adrenaline == 0,"restart restores party")
		for slot in member.loadout.slots:
			check(slot.is_ready(),"restart clears cooldowns")
	# Finish with the front hero down and a rear hero holding partial resources.
	view.state.units[0].health = 0
	view.state.units[1].energy = 3.25
	view.state.units[1].adrenaline = 2
	view.state.units[1].loadout.slots[0].remaining = 700
	view.state.units[3].health = 1
	scene._process(2.5)
	check(scene.stage == 1 and view.walking and view.state.units[0].health == 0,"defeated hero stays down")
	check(scene.orders.hero == view.state.units[1],"select first living hero from new stage")
	check(view.state.units[1].adrenaline == 3 and view.state.units[1].energy < 10 and view.state.units[1].loadout.slots[0].remaining > 0,"partial pools and timers persist")
	scene.restart()
	scene._process(90)
	check(scene.stage == 2 and view.state.outcome == "Victory","default auto party completes the route")
	setup.equip("Warrior",&"brace",0)
	setup.equip("Warrior",&"sweep",1)
	scene.route = setup.route(3,true)
	scene.restart()
	scene._process(90)
	check(scene.stage == 2 and view.state.outcome == "Victory" and not scene.can_resume(),"prepared party completes route with carried resources")
	setup.reset()
	setup.encounter_index = 2
	setup.opening_focus = 1
	setup.toggle_manual(&"mark")
	scene.route = setup.route(3,true)
	check(scene.route[0].title == "Burrower swarm" and scene.route[1].title == "Shield Wall" and scene.route[2].title == "Hollow Crossing","rotate route")
	check(scene.route[1].opening_focus == -1 and scene.route[1].party[1].priorities[0].manual_only,"preserve build and clear focus")
	scene.restart()
	# A lone wounded Ranger cannot heal between Toxic Bite cooldowns.
	for i in 3:
		view.state.units[i].health = 1 if i == 1 else 0
	scene._process(90)
	check(view.state.outcome == "Defeat" and scene.stage == 0 and not scene.can_resume(),"defeat stops travel")


func test_camera_travel(scene, view) -> void:
	var setup := preload("res://party/party_setup.gd").new(load("res://content/encounters/mark_and_execute.tres"))
	setup.encounter_index = 2
	scene.route = setup.route(4,true)
	scene.set_speed(1)
	scene.restart()
	var arena = view.get_node("Arena")
	var standard: Transform3D = arena.camera.transform
	for leg in 3:
		var start: Transform3D = arena.camera.transform
		view.state.outcome = "Victory"
		scene.recap_left = scene.RECAP_SECONDS
		scene._process(scene.RECAP_SECONDS)
		check(view.walking and arena.camera.transform.is_equal_approx(start),"walk begins at previous framing")
		scene._process(.75)
		var quarter: Transform3D = arena.camera.transform
		scene._pause()
		scene._process(5)
		check(arena.camera.transform.is_equal_approx(quarter),"paused camera")
		scene._pause()
		scene.set_speed(2)
		scene._process(.375)
		check(arena.camera.transform.is_equal_approx(standard),"unchanged camera halfway through walk")
		check(arena.near_camera.transform.is_equal_approx(arena.camera.transform),"foreground tracks camera")
		scene._process(.75)
		scene.set_speed(1)
		check(not view.walking and view.state.tick == 0,"walk finishes before combat")
		check(quarter.is_equal_approx(standard) and arena.camera.transform.is_equal_approx(standard),"fixed framing for every formation")


func test_activation_rows(scene, view) -> void:
	var battle: BattleSimulation = scene.battle
	var hero := battle.state.units[0]
	var brace := SkillSlotState.new(preload("res://content/skills/brace.tres"))
	battle.advance(.25)
	var attack := hero.action
	hero.loadout.slots.append(brace)
	check(battle.start(hero,brace,hero) and hero.action == attack,"instant preserves active attack")
	battle.advance(.1)
	view.refresh(battle.events)
	var card = view.cards[0]
	check(card.instant_skill == brace.definition and card.instant_icon.visible,"instant survives batched refresh")
	check(card.cast_icon.visible and card.instant_icon.position.y > card.cast_icon.position.y,"independent activation rows")
	check(card.instant_icon.visual == brace.definition.visual,"instant uses its own icon")
	var entry_x: float = card.instant_icon.position.x
	await capture("activation_entry")
	battle.advance(.15)
	view.refresh(battle.events)
	check(card.instant_icon.position.x > entry_x and card.instant_icon.modulate.a == 1.0,"instant settles into place")
	await capture("activation_rows")
	battle.advance(1.75)
	view.refresh(battle.events)
	check(card.instant_skill == brace.definition and card.instant_icon.modulate.a == 1.0,"instant stays visible after two seconds")
	var fury := SkillSlotState.new(preload("res://content/skills/berserkers_fury.tres"))
	hero.loadout.slots[-1] = fury
	check(battle.start(hero,fury,hero),"activate a second instant before the first expires")
	view.refresh(battle.events)
	check(card.instant_skill == fury.definition and card.instant_icon.visual == fury.definition.visual,"new instant immediately replaces the old row")
	battle.advance(4.5)
	view.refresh(battle.events)
	check(card.instant_skill == fury.definition and card.instant_icon.modulate.a == 1.0,"replacement gets its own full display time")
	battle.advance(.35)
	view.refresh(battle.events)
	var opacity: float = card.instant_icon.modulate.a
	check(opacity > 0 and opacity < 1 and card.cast_icon.modulate.a == 1.0,"only the instant fades")
	await capture("activation_exit")
	attack = hero.action
	battle.advance(.15)
	view.refresh(battle.events)
	check(not card.instant_icon.visible and hero.action == attack,"instant expires independently after five seconds")
	scene.get_node("Controls/Restart").pressed.emit()


func run() -> void:
	var scene = load("res://app/battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var view = scene.get_node("BattleView")
	test_arena(view)
	test_finish(scene,view)
	await test_activation_rows(scene,view)
	for tick in [30, 60, 145, 182, 280, 475, 1500]:
		scene._process(tick/60.0)
		await process_frame
		check(view.cursor == scene.battle.events.size(), "events received")
		var panel = view.get_node("Performance")
		if tick == 60:
			panel.unit_tab.pressed.emit()
			check(panel.current_tab == panel.Tab.UNIT and panel.selected_card.unit == scene.orders.hero,"unit tab follows current hero")
			scene.orders.select_hero(1)
			await process_frame
			check(panel.selected_card == view.cards[1],"unit tab follows selection changes")
			var hero: CombatantState = scene.orders.hero
			var slot := hero.loadout.slots[0]
			var icon = panel.skills.get_child(0).get_child(0)
			check(icon.visual == SkillVisual.for_skill(slot.definition,hero.definition),"skill panel shows selected hero's icon")
			check(icon.progress > 0 and icon.progress < 1 and is_equal_approx(icon.progress,slot.recharge_progress(hero)),"live radial cooldown")
			var timer := SkillSlotState.new(slot.definition)
			timer.start_cooldown(2.)
			check(timer.recharge_progress(hero) == 0.,"cooldown begins covered")
			timer.advance_cooldown(BattleState.HZ)
			check(timer.recharge_progress(hero) == 0.5,"halfway reveal uses actual duration")
			timer.advance_cooldown(0.)
			check(timer.recharge_progress(hero) == 0.5,"paused recharge holds the sweep")
			timer.advance_cooldown(BattleState.HZ)
			check(timer.recharge_progress(hero) == 1.,"ready skill fully revealed")
			var poison := hero.apply_status(preload("res://content/statuses/poison.tres"),3,1,2.).instance
			poison.remaining = BattleState.HZ
			view.refresh(scene.battle.events)
			var effect_cell = panel.effects.get_child(0)
			var effect_icon = effect_cell.get_child(0)
			check(effect_icon.progress == 0.5 and effect_cell.has_meta("inspect"),"status shows remaining duration and tooltip")
			if "--capture" in OS.get_cmdline_user_args():
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.godot/unit_tab.png")
			poison.remaining = BattleState.HZ/2
			view.refresh(scene.battle.events)
			check(effect_icon.progress == 0.25,"effect darkens as time runs out")
			poison.reset_duration(0.)
			view.refresh(scene.battle.events)
			check(effect_icon.progress == 1.,"untimed effect remains fully visible")
			hero.remove_instance(poison)
			view.refresh(scene.battle.events)
			check(not effect_cell.visible,"removed effect leaves the panel")
		var damage: int = panel.metrics.team.damage
		check(damage == 460 - view.state.units[3].health,"effective team damage")
		var count: int = view.history.size()
		view.refresh(scene.battle.events)
		check(view.history.size() == count and panel.metrics.team.damage == damage,"no duplicates")
		if tick == 60:
			check(scene.battle.state.units[3].has_status(&"Mark"), "mark visible")
		if tick == 145:
			check(scene.battle.state.units[3].loadout.get_slot(0).remaining > 0, "enemy charge interrupted")
		if tick == 182:
			check(not scene.battle.state.units[3].has_status(&"Mark"), "Mark consumed")
		if tick == 1500:
			check(scene.battle.state.outcome == "Victory", "completed")
			check(is_equal_approx(panel.summary().dps,460.0*60/view.state.tick),"final DPS")
			check(panel.metrics.team.taken - panel.metrics.team.healing == 190 - view.state.units[0].health,"damage and healing reconcile")
			check(panel.metrics.heroes[1].interrupts > 0 and panel.metrics.heroes[2].cleansed > 0,"support stats")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/battle%d.png" % tick)
		if tick == 475:
			check(not panel.showing_log,"Team DPS is the first tab")
			panel.log_tab.pressed.emit()
			panel.log_tab.pressed.emit()
			check(panel.showing_log,"access battle log")
			panel.dps_tab.pressed.emit()
			check(not panel.showing_log,"return to Team DPS")
			panel.switch_mode()
			check(panel.showing_log,"shortcut switches to battle log")
			if "--capture" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.godot/meter_log.png")
		scene.get_node("Controls/Restart").pressed.emit()
		check(not panel.showing_log and panel.metrics.team.damage == 0,"meter reset")
		check(view.cards.size() == 4 and view.history.is_empty() and scene.battle.state.tick == 0, "clean restart")
		for unit in scene.battle.state.units:
			check(unit.in_category(StatusDefinition.Category.AILMENT).is_empty() and unit.status_time(&"Aegis") == 0 and unit.statuses.is_empty() and unit.action == null and unit.delays.is_empty() and unit.health == unit.definition.max_health, "fresh unit")
	check(view.previous.outcome == "Victory","previous attempt saved")
	scene.pause_button.pressed.emit()
	scene._process(1.0)
	check(scene.battle.state.tick == 0,"pause")
	scene.pause_button.pressed.emit()
	scene.speed_button.pressed.emit()
	scene._process(1.0)
	check(scene.battle.state.tick == 120,"resume and speed")
	scene._process(15.0)
	check(is_equal_approx(view.previous.dps,view.get_node("Performance").summary().dps),"playback speed independent")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/recap.png")
	for fight in ["bombardier","burrowers"]:
		scene.encounter = load("res://content/encounters/" + fight + ".tres")
		scene.restart()
		scene.set_speed(1)
		check(view.previous.is_empty(),"separate encounter results")
		check(view.cards.size() == 6 and view.state.focus_id == -1,"new lineup")
		scene._focus(4)
		scene._process(1.0)
		check(view.cards[4].focused,"focus indicator")
		if fight == "bombardier":
			check(view.cards[1].warning and view.cards[2].warning and not view.cards[0].warning,"rear warnings")
			check(view.cards[4].actor.global_position.x > view.cards[5].actor.global_position.x,"escorts screen Bombardier")
			for card in view.cards:
				var point: Vector2 = card.actor.global_position-Vector2(0,55)
				check(card.is_unit_at(point) and card.is_unit_at(card.get_global_rect().get_center()),"matching actor and nameplate")
				for other in view.cards:
					if other != card:
						check(not other.is_unit_at(point),"distinct actor targets")
		else:
			scene._process(0.6)
			check(view.state.units[0].in_category(StatusDefinition.Category.AILMENT).size() == 3,"stacked bites")
			var front = view.cards[0]
			check(front.popups.size() == 3,"three simultaneous hits have separate numbers")
			check(front.popups[0].icon != null and front.popups[0].icon.visual == front.skill_styles[3][front.popups[0].source],"bite uses source skill icon")
			view.refresh(scene.battle.events)
			check(front.popups.size() == 3,"refresh does not repeat hits")
		if "--capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/" + fight + ".png")
		if fight == "burrowers":
			var card = view.cards[0]
			var heal := BattleEvent.new(view.state.tick,2,0,"Heal",&"heal")
			heal.amount = 12
			card.react(heal)
			var ticks: Array[BattleEvent] = []
			var context := EffectContext.new(view.state.tick,view.state.units[3],card.unit,null,ticks)
			context.periodic_hit(StatusInstance.new(preload("res://content/statuses/poison.tres"),3,3,1.,0))
			card.react(ticks[0])
			check(card.popups[4].icon.visual.icon == &"skull","poison tick uses the ailment icon")
			card.refresh(view.state)
			check(card.popups.size() == 5 and card.popups[3].text == "+12" and card.popups[4].text == "−3","mixed effects show signed amounts")
			await capture("effect_numbers")
			scene._pause()
			scene._process(1.0)
			check(card.popups.size() == 5,"paused numbers remain")
			scene._pause()
			scene._process(0.6)
			check(card.popups.size() == 2,"only older hits expire")
			scene._process(0.25)
			for popup in card.popups:
				check(popup.born > heal.tick,"only newer effects remain")
			scene._process(0.2)
			var poison_numbers: Array = card.popups.filter(func(p): return p.source == &"Poison")
			check(poison_numbers.size() == 1 and poison_numbers[0].text == "−30","three Burrowers produce one Poison number")
		scene._focus(4)
		check(view.state.focus_id == -1,"clear focus")
		scene._process(90.0)
		check(not view.state.outcome.is_empty(),"group encounter completes")
	scene.encounter = preload("res://content/encounters/shield_wall.tres")
	scene.restart()
	check(view.cards.size() == 12,"three heroes and nine guards")
	for i in range(3,12):
		var guard = view.cards[i]
		check(guard.actor.scale == Vector2.ONE,"grid keeps full-size actors")
		check(guard._plate().size.y <= 14,"grid uses a compact resource bar")
		var foot: Vector2 = guard.actor.global_position
		var point := foot-Vector2(0,45)
		check(view.get_node("Arena").get_global_rect().has_point(foot),"guard inside field")
		check(view.get_node("Arena").get_global_rect().encloses(guard.get_global_rect()),"guard nameplate inside field")
		check(guard.is_unit_at(guard.get_global_rect().get_center()),"guard nameplate clickable")
		check(guard.is_unit_at(point),"guard clickable")
		for other in view.cards:
			if other != guard:
				check(not other.is_unit_at(point),"distinct guard targets")
				check(not other.is_unit_at(guard.get_global_rect().get_center()),"unambiguous nameplate target")
				check(not other.get_global_rect().intersects(guard.get_global_rect()),"distinct guard nameplates")
		if i >= 6:
			check(guard.anchor.x > view.cards[i-3].anchor.x and guard.anchor.y == view.cards[i-3].anchor.y,"three ranks")
		if i%3 != 0:
			check(guard.anchor.y > view.cards[i-1].anchor.y,"three depth slots")
		scene._focus(i)
		check(view.state.focus_id == i,"focus guard")
	await capture("shield_wall")
	test_presentation_parity(scene)
	scene.preview_arena = preload("res://content/arenas/forest.tres")
	test_presentation_parity(scene)
	scene.preview_arena = null
	await test_route(scene,view)
	test_camera_travel(scene,view)
	scene.queue_free()
	await process_frame
	await test_display_resize()
	print("Scene checks finished. Failed = ",failed)
	quit(1 if failed else 0)
