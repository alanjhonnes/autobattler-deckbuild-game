extends SceneTree

# Exercise pointer routing through nested skill controls and scroll containers.
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ",message)
		failed = true

func motion(pos: Vector2, previous: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.relative = pos-previous
	if held: event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func click(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = down
	if down: event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func drag(source: Control, target: Control) -> void:
	var start := source.get_global_rect().get_center()
	var end := target.get_global_rect().get_center()
	motion(start,Vector2.ZERO)
	click(start,true)
	motion(start+Vector2(16,0),start,true)
	motion(end,start+Vector2(16,0),true)
	check(root.gui_is_dragging(),"drag starts on "+source.name)
	click(end,false)
	await process_frame
	await process_frame

func run() -> void:
	var main = load("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	main.screen.find_child("Story",true,false).pressed.emit()
	var screen = main.screen.page
	var game = main.screen.game
	screen.find_child("Ranger",true,false).pressed.emit()
	game.change_equipment("Hero","secondary","Warrior")
	for key in game.rules:
		if key not in game.data.learned: game.data.learned.append(key)
	game.place_skill("Hero","venom_dart",0)
	screen.find_child("Prepare",true,false).pressed.emit()
	check(screen.party_tab=="Build","village opens Build")
	screen._set_party_tab("Attributes")
	screen._go("Village")
	screen._go("Party")
	check(screen.party_tab=="Build","reopening Party resets the selected tab")
	await create_timer(.3).timeout
	var editor = screen.canvas.get_node("BuildEditor")
	var hero: Dictionary = game.data.heroes.Hero
	for slot in ["Slot0","Slot-1"]:
		var item := editor.find_child(slot,true,false) as Button
		motion(item.get_global_rect().get_center(),Vector2.ZERO)
		await create_timer(.42).timeout
		check(item.tooltip_text.is_empty() and is_instance_valid(editor.tips.preview) and editor.tips.source==item,"floating inspection "+slot)
	var raise := editor.find_child("RaiseMarksmanship",true,false) as Button
	raise.pressed.emit()
	var down := editor.find_child("RefundMarksmanship",true,false) as Button
	motion(down.get_global_rect().get_center(),Vector2.ZERO)
	await process_frame
	var damage: Label = editor.rows[0][2]
	check(damage.text=="13 → 12  (-1)" and damage.get_theme_color("font_color")==editor.ROSE,"refund previews damage loss in red")
	check(editor.rows[1][2].text=="1","refund leaves Poison stack count unchanged")
	down.pressed.emit()
	check(editor.rows[0][2].text.contains("Min"),"no refund below rank zero")
	# Allow the refreshed skill list to lay out before targeting a row by position.
	await process_frame
	await process_frame
	var row: Control = editor.rows[0][0]
	motion(row.get_global_rect().get_center(),Vector2.ZERO)
	await create_timer(.3).timeout
	check(editor.rows[0][2].text.contains("12 → 13"),"restore next rank on exit")
	check(not is_instance_valid(editor.tips.preview),"effect chart is unobstructed")
	check(is_instance_valid(editor.chart),"scaling chart on hover")
	if is_instance_valid(editor.chart):
		var curve: PackedFloat32Array = editor.chart.series["Marksmanship"]
		check(curve[0] == 12 and curve[1] == 13 and editor.chart.ranks.get("Marksmanship",0) == 0,"Story chart keeps attack-adjusted damage and build rank")
	check(editor.attributes.Marksmanship.modulate.a > editor.attributes.Strength.modulate.a,"highlight governing attribute")
	var attr: Control = editor.attributes["Wilderness Survival"]
	motion(attr.get_global_rect().get_center(),Vector2.ZERO)
	await process_frame
	check(editor.rows[0][0].modulate.a < editor.rows[1][0].modulate.a,"dim hit while inspecting poison")
	for action in ["Raise","Refund"]:
		var btn: Button = editor.find_child(action+"Wilderness Survival",true,false)
		var pos := btn.get_global_rect().get_center()
		motion(pos,Vector2.ZERO)
		await process_frame
		check(editor.rows[0][0].modulate.a < editor.rows[1][0].modulate.a,action+" hover keeps poison highlighted")
		if action=="Refund":
			check(editor.rows[1][2].text.contains("No change") and editor.rows[1][2].get_theme_color("font_color")==editor.MUTED,"rounded poison stays neutral")
		click(pos,true)
		click(pos,false)
		await process_frame
		check(hero.attributes.get("Wilderness Survival",-1)==(1 if action=="Raise" else 0),action+" changes rank")
		check(editor.rows[0][0].modulate.a < editor.rows[1][0].modulate.a,action+" keeps highlight after click")
	motion(Vector2(5,5),Vector2.ZERO)
	await process_frame
	check(editor.rows[0][0].modulate.a==1.,"leaving attribute clears highlight")
	var first: Button = editor.library.find_child("Availableapply_bandage",true,false)
	editor.library.ensure_control_visible(first)
	await process_frame
	var key := String(first.name).trim_prefix("Available")
	await drag(first,editor.find_child("Slot0",true,false))
	check(hero.bar[0]==key,"library drop swaps equipped skill")
	await drag(editor.find_child("Slot0",true,false),editor.find_child("Slot1",true,false))
	check(hero.bar[1]==key,"reorder bar")
	await drag(editor.find_child("Slot-1",true,false),editor.find_child("ReturnSkill",true,false))
	check(hero.passive=="","return passive by drag")
	editor._filter(2)
	check(editor.library.get_child(0).get_child_count()==3,"passive quick filter shows all Ranger choices")
	await process_frame
	await process_frame
	await drag(editor.library.find_child("Availablewild_strikes",true,false),editor.find_child("Slot-1",true,false))
	check(hero.passive=="wild_strikes","equip passive by drag")
	editor._filter(0)
	var expected := []
	for card in editor.library.get_child(0).get_children():
		var id := String(card.name).trim_prefix("Available")
		if game.rules.has(id) and game.rules[id].skill.title.containsn("venom"): expected.append(card.name)
	editor._advanced()
	editor.modal.find_children("*","LineEdit",true,false)[0].text = "venom"
	editor.modal.find_child("Apply",true,false).pressed.emit()
	var matches: Array = editor.library.get_child(0).get_children().map(func(card): return card.name)
	check("Availablevenom_dart" in expected and matches == expected,"advanced name filter returns every available Venom skill")
	for skill_id in game.data.learned:
		if hero.bar.size()==8: break
		if skill_id not in hero.bar: game.place_skill("Hero",skill_id,hero.bar.size())
	editor._refresh()
	await process_frame
	check(hero.bar.size()==8 and game.valid(game.data),"save a full Story loadout")
	check(editor.equipped.get_child(0).get_child_count()==9,"eight actives plus passive")
	game.quest()
	game.deploy("road",["Hero"])
	var encounter: EncounterDefinition = game.encounter()
	check(encounter.party[0].passive.id == &"wild_strikes", "selected Ranger passive enters combat")
	check(encounter.loadout.active_slots==8 and encounter.party[0].priorities.size()==8,"full bar enters combat")
	print("Story Build input failed = ",failed)
	quit(int(failed))
