extends SceneTree

func _initialize():
	run.call_deferred()

func move(point):
	var e = InputEventMouseMotion.new()
	e.position = point
	e.global_position = point
	root.push_input(e,true)

func click(point,pressed):
	var e = InputEventMouseButton.new()
	e.position = point
	e.global_position = point
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	root.push_input(e,true)

func key(code,pressed):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	root.push_input(e,true)

var failed := false

func check(ok: bool, reason: String):
	if not ok:
		printerr("FAIL ",reason)
		failed = true


func settle():
	for i in 4:
		await process_frame


func hover(node):
	move(node.get_global_rect().get_center())
	await create_timer(0.38).timeout
	await settle()


func tap(code):
	key(code,true)
	key(code,false)


func press(point):
	move(point)
	click(point,true)
	click(point,false)


func capture(id):
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/tooltip_"+id+".png")


func run():
	var main = load("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	main.show_party()
	var editor = main.screen
	var tips = editor.tips
	await settle()
	await hover(editor.get_node("Items/Weapon"))
	check(tips.preview != null and tips.shown.get("title") == "Weapon","disabled selector")
	tap(KEY_ESCAPE)
	await settle()
	check(main.screen == editor and not tips.preview,"Esc dismisses without leaving")
	editor.setup.set_secondary("Warrior","Sorcerer")
	editor._refresh()
	await settle()
	var ranger = editor.setup.builds.Ranger
	var rule = editor.setup.rules[&"venom_dart"]
	var content = preload("res://app/tooltip_content.gd")
	ranger.adjust("Wilderness Survival",1)
	ranger.adjust("Wilderness Survival",1)
	var dart = content.describe(ranger.tuned(rule.skill),ranger.configure(editor.setup.roster.Ranger),rule,false)
	check(dart.body.contains("12 damage") and dart.glossary.contains("10 damage per second"),"poison uses tuned effect")
	var skill = editor.get_node("Library/Skills/Skill_fireball")
	await hover(skill)
	check(tips.shown.get("title") == "Fireball","hover skill")
	if not tips.preview:
		quit(1)
		return
	key(KEY_ALT,true)
	var card = tips.preview
	var area = card.get_global_rect()
	check(not area.intersects(skill.get_global_rect()) and root.get_visible_rect().encloses(area),"placement")
	var pin = card.get_node("%Pin").get_global_rect().get_center()
	press(pin)
	key(KEY_ALT,false)
	await settle()
	check(not tips.preview and tips.get_child_count() == 1,"pin")
	var grip = card.position + Vector2(50,30)
	move(grip)
	click(grip,true)
	move(Vector2(80,365))
	click(Vector2(80,365),false)
	await settle()
	check(card.position.distance_to(Vector2(30,335)) < 3,"drag card")
	for i in 2:
		editor.get_node("Items/Raise1").pressed.emit()
	await settle()
	await hover(editor.get_node("Library/Skills/Skill_fireball"))
	check(tips.get_child_count() == 2 and tips.shown.get("body","").contains("30 damage"),"fresh scaled preview")
	check(card.find_children("*","Label",true,false).any(func(l): return l.text.contains("25 damage")),"frozen value")
	check(not card.get_global_rect().intersects(tips.preview.get_global_rect()), "comparison keeps both cards readable")
	await capture("comparison")
	key(KEY_ALT,true)
	tap(KEY_P)
	key(KEY_ALT,false)
	check(tips.get_child_count()==2 and not tips.preview,"keyboard pin")
	tap(KEY_ESCAPE)
	await settle()
	check(tips.get_child_count() == 1,"dismiss newest")
	tips.reset()
	var weapon = editor.get_node("Items/Weapon")
	press(weapon.get_global_rect().get_center())
	await settle()
	if not weapon.menu:
		check(false,"open weapon picker")
		quit(1)
		return
	var staff = weapon.menu.get_child(0).get_child(1)
	await hover(staff)
	check(not tips.preview.get_global_rect().intersects(weapon.menu.get_global_rect()),"weapon options remain clear")
	check(tips.shown.get("title") == "Staff","weapon preview")
	check(tips.shown.get("weapon_stats",{}).keys()==["Attack damage","Attack time","DPS"],"weapon preview shows all three attack stats")
	await capture("weapon")
	if tips.preview:
		press(tips.preview.get_node("%Pin").get_global_rect().get_center())
	await settle()
	check(weapon.menu != null and weapon.text == "Two-handed sword" and tips.get_child_count() == 1,"weapon pin is passive")
	tap(KEY_ESCAPE)
	await settle()
	check(weapon.menu != null,"Esc keeps picker open after dismissing pin")
	move(Vector2.ZERO)
	tap(KEY_DOWN)
	await create_timer(0.4).timeout
	check(tips.shown.get("title") == "Staff","keyboard inspection")
	tap(KEY_ENTER)
	await settle()
	check(editor.get_node("Items/Weapon").text == "Staff","keyboard equips weapon")
	main.setup.reset()
	main.start_battle()
	var arena = main.screen
	arena.set_process(false)
	tips = arena.tips
	await settle()
	arena.orders.click_unit(0)
	await settle()
	await hover(arena.orders.controls[0])
	check(tips.shown.get("title") == "Execute","battle preview")
	var order = arena.orders.controls[0]
	var slot = arena.orders.hero.loadout.get_slot(0)
	check(order.get_node("Type").accessibility_name=="Attack" and order.get_node("Status").accessibility_name=="Adrenaline","combat type and cost icons")
	var previous_work = slot.work_remaining
	slot.work_remaining = 30
	arena.orders.refresh()
	check(order.get_node("Status").accessibility_name=="Cooldown","remaining cooldown replaces the cost icon")
	slot.work_remaining = previous_work
	arena.orders.refresh()
	key(KEY_ALT,true)
	await settle()
	if tips.preview:
		check(tips.preview.get_node("%Glossary").visible,"relationship glossary")
	await capture("battle")
	move(Vector2(5,5))
	await settle()
	check(tips.preview != null,"Alt locks preview away from source")
	move(arena.orders.controls[0].get_global_rect().get_center())
	key(KEY_ALT,false)
	tap(KEY_F2)
	await settle()
	check(tips.shown.get("title") == "Mark","refresh under stationary pointer")
	if tips.preview:
		press(tips.preview.get_node("%Pin").get_global_rect().get_center())
	await settle()
	check(arena.orders.aiming == -1 and arena.orders.hero.pending == null,"pin does not activate skill")
	arena.orders.choose(0)
	var aiming = arena.orders.aiming
	tap(KEY_ESCAPE)
	await settle()
	check(main.screen == arena and arena.orders.aiming == aiming and aiming >= 0,"dismiss before cancel aim")
	tap(KEY_ESCAPE)
	await settle()
	check(arena.orders.aiming == -1,"second Esc cancels aim")
	await hover(arena.get_node("BattleView/Performance/BattleLog"))
	check(tips.shown.get("title") == "Battle statistics","compact hint")
	key(KEY_ALT,true)
	tap(KEY_P)
	key(KEY_ALT,false)
	move(Vector2.ZERO)
	arena._process(35.0)
	await settle()
	check(arena.stage >= 1 and tips.get_child_count()==1,"pin survives travel")
	arena.open_menu.emit()
	await settle()
	check(tips.get_child_count()==0,"suspension clears pins")
	main.screen.get_node("Buttons/Resume").pressed.emit()
	await hover(arena.get_node("BattleView/Performance/BattleLog"))
	key(KEY_ALT,true)
	tap(KEY_P)
	key(KEY_ALT,false)
	arena._process(800)
	await settle()
	check(arena.camp != null and tips.get_child_count()==0,"camp clears pins")
	main.queue_free()
	await settle()
	print("Inspection checks finished. Failed = ",failed)
	quit(1 if failed else 0)
