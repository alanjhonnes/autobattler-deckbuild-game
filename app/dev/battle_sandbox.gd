extends "res://app/screen.gd"

signal closed

const Setup = preload("res://app/dev/sandbox_setup.gd")
const QuickTest = preload("res://app/dev/sandbox_quick_test.gd")
const Actor = preload("res://combat/view/pixel_actor.gd")
const Store = preload("res://app/save_store.gd")
const BATTLE = preload("res://app/battle.tscn")
const EMPTY := "—"
var setup := Setup.new()
var preset_path := "user://battle_sandbox_v1.json"
var presets := {}
var side := 0
var selected := 0
var board := Control.new()
var inspector := Control.new()
var editor := Control.new()
var preset_name := LineEdit.new()
var preset_picker: OptionButton
var arena_picker: OptionButton
var fight_picker: OptionButton
var feedback: Label
var launch: Button
var quick: Button
var inspect_ai: Button
var report: QuickTest
var last_test := {}
var battle


func _ready() -> void:
	add_child(editor)
	editor.size = Vector2(1280,800)
	editor.add_child(board)
	editor.add_child(inspector)
	presets = Store.read(preset_path)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_header()
	_refresh()


func _layout() -> void:
	if battle:
		scale = Vector2.ONE
		size = get_viewport_rect().size
	else:
		fit_screen(800,1280)
	editor.position = (size-editor.size)*0.5
	if report:
		report.position = editor.position
	queue_redraw()


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)
	if battle or report: return
	var origin := editor.position
	for bounds in [Rect2(24,90,632,574),Rect2(674,90,582,574),Rect2(24,680,1232,96)]:
		draw_style_box(frame(PANEL,EDGE,10),Rect2(origin+bounds.position,bounds.size))


func _picker(parent: Control, key: String, x: int, y: int, width: int, titles: Array, index: int, callback: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = key
	picker.fit_to_longest_item = false
	picker.position = Vector2(x,y)
	picker.size = Vector2(width,36)
	style(picker)
	for mode in ["normal","hover","pressed","focus","disabled"]:
		picker.get_theme_stylebox(mode).content_margin_left = 9
	for title in titles:
		picker.add_item(title)
	picker.select(index)
	picker.item_selected.connect(callback)
	parent.add_child(picker)
	return picker


func _header() -> void:
	button(editor,"Menu","‹  Tools",Rect2(24,26,94,40),closed.emit)
	caption(editor,"Battle Sandbox",Rect2(138,22,260,46),GOLD,28,true)
	var levels := setup.arenas.keys()
	arena_picker = _picker(editor,"Arena",406,28,209,levels.map(func(id): return "Arena  ·  "+id.capitalize()),levels.find(setup.arena),func(i): setup.arena = levels[i])
	fight_picker = _picker(editor,"Encounter",628,28,267,Setup.CATALOG.encounters.map(func(f): return f.title),0,_change_enemies)
	fight_picker.tooltip_text = "Replace enemies and keep your party. Reset teams restores both sides."
	button(editor,"Reset","Reset teams",Rect2(908,28,135,36),_reset)
	launch = button(editor,"Launch","Start battle   ›",Rect2(1056,24,200,44),_start,true)
	caption(editor,"PRESETS",Rect2(44,694,100,36),GOLD)
	preset_picker = _picker(editor,"Presets",145,694,280,["Saved setups"],0,_load_preset)
	preset_name.placeholder_text = "Name this setup"
	preset_name.max_length = 40
	preset_name.position = Vector2(444,694)
	preset_name.size = Vector2(267,36)
	editor.add_child(preset_name)
	button(editor,"Save","Save preset",Rect2(722,694,136,36),_save_preset)
	quick = button(editor,"QuickTest","Quick test   ›",Rect2(1060,694,175,36),_quick_test)
	quick.tooltip_text = "Simulate up to 120 seconds with automatic orders and compare with the last test."
	inspect_ai = button(editor,"InspectAI","Inspect AI   ›",Rect2(877,694,164,36),_start.bind(true))
	inspect_ai.tooltip_text = "Open this setup in the AI & Skill Priority Inspector."
	feedback = caption(editor,"",Rect2(44,735,1170,28),MINT)
	_preset_list()


func _preset_list() -> void:
	preset_picker.clear()
	preset_picker.add_item("Load a preset…")
	var names := presets.keys()
	names.sort()
	for title in names:
		preset_picker.add_item(title)
	for i in Setup.DEMOS.size():
		preset_picker.add_item(Setup.DEMOS[i])
		preset_picker.set_item_metadata(preset_picker.item_count-1,i)
	preset_picker.disabled = false
	preset_picker.select(0)


func _save_preset() -> void:
	var title := preset_name.text.strip_edges()
	if not title:
		feedback.text = "Enter a name to save this setup."
		return
	var updated := presets.duplicate()
	updated[title] = setup.serialize()
	if not Store.write(preset_path,updated):
		feedback.text = "Could not save the preset."
		return
	presets = updated
	_preset_list()
	feedback.text = "Saved  ·  "+title


func _load_preset(index: int) -> void:
	if index == 0: return
	var title := preset_picker.get_item_text(index)
	preset_picker.select(0)
	var demo = preset_picker.get_item_metadata(index)
	var data: Dictionary = setup.demonstration(demo) if demo != null else presets[title]
	if not setup.restore(data):
		feedback.text = "Cannot load this preset. Check its units, arena and skills."
		return
	preset_name.text = title
	arena_picker.select(setup.arenas.keys().find(setup.arena))
	fight_picker.select(setup.encounter)
	_select(0,0)
	feedback.text = "Loaded  ·  "+title


func _reset(index := -1) -> void:
	setup.reset(fight_picker.selected if index < 0 else index)
	preset_name.clear()
	_select(0,0)


func _change_enemies(index: int) -> void:
	setup.encounter = index
	setup.teams[1] = Setup.CATALOG.encounters[index].enemies.map(setup.entry)
	_select(side,selected if side == 0 else 0)


func _select(team: int, index: int) -> void:
	side = team
	selected = index
	_refresh()


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	_clear(board)
	_clear(inspector)
	_formation()
	_details(setup.teams[side][selected])
	var issue := ""
	for team in 2:
		for index in setup.teams[team].size():
			var data: Dictionary = setup.teams[team][index]
			for id in data.skills:
				var reason := setup.restriction(data,id)
				if reason:
					var card := board.get_node("Unit%d_%d" % [team,index]) as Button
					card.get_theme_stylebox("normal").border_color = ROSE
					if not issue:
						issue = "%s slot %d   ·   %s cannot use %s. %s." % ["Enemy" if team else "Party",index+1,setup.units[data.id].title,setup.rules[id].skill.title,reason]
					break
	launch.disabled = not issue.is_empty()
	quick.disabled = launch.disabled
	inspect_ai.disabled = launch.disabled
	feedback.text = issue if issue else "Sandbox battles use isolated units. Saving under an existing name replaces that preset."
	feedback.add_theme_color_override("font_color",ROSE if issue else MUTED)


func _formation() -> void:
	for team in 2:
		var roster: Array = setup.teams[team]
		var y := 103+team*266
		var title := "PARTY" if team == 0 else "ENEMIES"
		caption(board,"%s     %d / %d" % [title,roster.size(),Setup.CAPACITY[team]],Rect2(44,y,175,32),MINT if team == 0 else ROSE)
		var add := button(board,"Add%d" % team,"+ Add unit",Rect2(513,y,123,32),_add.bind(team))
		add.disabled = roster.size() >= Setup.CAPACITY[team]
		for i in Setup.CAPACITY[team]:
			var rect := Rect2(44+(i%3)*200,y+40+floori(i/3.0)*74,192,68)
			if i >= roster.size():
				var blank := button(board,"Empty%d_%d" % [team,i],"+",rect,_add.bind(team))
				blank.tooltip_text = "Append to the formation"
				continue
			var data: Dictionary = roster[i]
			var unit: CombatantDefinition = setup.units[data.id]
			var card := button(board,"Unit%d_%d" % [team,i],"",rect,_select.bind(team,i))
			style(card,false,team == side and i == selected)
			card.clip_contents = true
			card.set_drag_forwarding(_drag.bind(team,i),_can_drop.bind(team),_drop.bind(team,i))
			card.tooltip_text = "Drag onto another unit on this side to swap positions."
			var actor := Actor.new()
			actor.enemy = team == 1
			actor.profile = unit.appearance
			actor.weapon = setup.weapons[data.weapon]
			actor.position = Vector2(30,59)
			actor.scale = Vector2.ONE*(0.30 if unit.primary else 0.23)
			card.add_child(actor)
			caption(card,"%02d   ·   Lv %d" % [i+1,data.level],Rect2(57,3,127,20),GOLD,13)
			var name_label := caption(card,unit.title,Rect2(57,22,127,23),IVORY,14)
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			caption(card,"%d%% HP" % data.hp,Rect2(57,44,126,20),MINT,13)
	caption(board,"Drag to swap slots. Slot 1 leads each side.",Rect2(44,635,570,22),MUTED,14)


func _drag(_at: Vector2, team: int, index: int) -> Variant:
	var preview := Label.new()
	preview.text = setup.units[setup.teams[team][index].id].title
	board.get_node("Unit%d_%d" % [team,index]).set_drag_preview(preview)
	return Vector2i(team,index)


func _can_drop(_at: Vector2, payload: Variant, team: int) -> bool:
	return payload is Vector2i and payload.x == team and payload.y >= 0 and payload.y < setup.teams[team].size()


func _drop(at: Vector2, payload: Variant, team: int, index: int) -> void:
	if not _can_drop(at,payload,team): return
	var roster: Array = setup.teams[team]
	var old = roster[index]
	roster[index] = roster[payload.y]
	roster[payload.y] = old
	_select(team,index)


func _add(team: int) -> void:
	if setup.teams[team].size() >= Setup.CAPACITY[team]: return
	var source := Setup.CATALOG.encounters[setup.encounter]
	setup.teams[team].append(setup.entry(source.party[0] if team == 0 else source.enemies[0]))
	_select(team,setup.teams[team].size()-1)


func _remove() -> void:
	var roster: Array = setup.teams[side]
	if roster.size() > 1:
		roster.remove_at(selected)
		_select(side,mini(selected,roster.size()-1))


func _duplicate_unit() -> void:
	var roster: Array = setup.teams[side]
	if roster.size() >= Setup.CAPACITY[side]: return
	roster.append(roster[selected].duplicate(true))
	_select(side,roster.size()-1)


func _promote(slot: int) -> void:
	var order: Array = setup.teams[side][selected].skills
	var previous := slot-1
	while previous > 0 and not order[previous]:
		previous -= 1
	var skill = order[slot]
	order[slot] = order[previous]
	order[previous] = skill
	_refresh()


func _number(data: Dictionary, key: String, title: String, x: int, y: int, width: int, minimum: int, maximum: int) -> void:
	caption(inspector,title,Rect2(x,y,width,23),MUTED,14)
	var box_input := SpinBox.new()
	box_input.name = key
	box_input.min_value = minimum
	box_input.max_value = maximum
	box_input.value = data.get(key,0)
	box_input.position = Vector2(x,y+24)
	box_input.size = Vector2(width,34)
	box_input.value_changed.connect(func(value):
		data[key] = int(value)
		if key in ["level","hp"]:
			_clear(board)
			_formation()
	)
	inspector.add_child(box_input)


func _flag(data: Dictionary, key: String, title: String, x: int, width: int) -> void:
	var toggle := button(inspector,key,title,Rect2(x,607,width,36),func(): pass)
	toggle.toggle_mode = true
	toggle.button_pressed = data[key]
	var update := func(enabled):
		data[key] = enabled
		toggle.text = title+("  ✓" if enabled else "")
		style(toggle,false,enabled)
	update.call(data[key])
	toggle.toggled.connect(update)


func _details(data: Dictionary) -> void:
	var unit: CombatantDefinition = setup.units[data.id]
	var title := "Party" if side == 0 else "Enemy"
	caption(inspector,"%s   /   Slot %d" % [title,selected+1],Rect2(694,103,330,34),GOLD,21,true)
	var copy := button(inspector,"Duplicate","Duplicate",Rect2(990,104,125,32),_duplicate_unit)
	copy.disabled = setup.teams[side].size() >= Setup.CAPACITY[side]
	copy.tooltip_text = "Copy this unit, including skills, ranks and overrides, to the next open slot."
	var remove := button(inspector,"Remove","Remove",Rect2(1125,104,110,32),_remove)
	remove.disabled = setup.teams[side].size() == 1
	var ids := setup.units.keys()
	_picker(inspector,"Template",694,151,206,ids.map(func(id): return setup.units[id].title),ids.find(data.id),func(i):
		setup.teams[side][selected] = setup.entry(setup.units[ids[i]])
		_refresh()
	)
	var weapons := setup.weapons.keys()
	_picker(inspector,"Weapon",910,151,325,weapons.map(func(key): return key.trim_prefix("natural_").capitalize()+"  ·  Natural" if key.begins_with("natural_") else setup.weapons[key].title),weapons.find(data.weapon),func(i):
		data.weapon = weapons[i]
		_refresh()
	)
	var schools := Setup.CATALOG.professions.filter(func(p): return p != unit.primary)
	var secondary := _picker(inspector,"Secondary",694,197,206,["No secondary"]+schools.map(func(p): return p.title),schools.find(Setup.CATALOG.find_profession(data.secondary))+1,func(i):
		data.secondary = String(schools[i-1].id) if i else ""
		for key in data.ranks.keys():
			if key not in unit.primary.attributes:
				data.ranks.erase(key)
		_refresh()
	)
	secondary.disabled = not unit.primary
	var passives := setup.passives.keys()
	_picker(inspector,"Passive",910,197,325,["No passive"]+passives.map(func(id): return setup.passives[id].title),passives.find(data.passive)+1,func(i): data.passive = passives[i-1] if i else "")
	_number(data,"level","Level",694,244,91,1,Setup.TABLE.max_level)
	_number(data,"armor","Armor",795,244,91,0,1000)
	_number(data,"hp","Health %",896,244,99,1,100)
	_number(data,"energy","Energy %",1005,244,102,0,100)
	_number(data,"adrenaline","Adrenaline",1117,244,118,0,unit.max_adrenaline)
	if unit.primary:
		var attributes := unit.primary.attributes.duplicate()
		if data.secondary: attributes.append_array(Setup.CATALOG.find_profession(data.secondary).attributes)
		for i in attributes.size():
			_number(data.ranks,attributes[i],attributes[i],694+i*137,311,131,0,Setup.Build.MAX_RANK)
	else:
		caption(inspector,"Level 1 uses base stats. Higher levels use expedition scaling.",Rect2(694,320,535,34),MUTED)
	caption(inspector,"SKILL PRIORITY   ·   FIRST TO LAST",Rect2(694,383,531,26),GOLD,14)
	var keys := setup.rules.keys()
	keys.sort_custom(func(a,b): return setup.rules[a].skill.title < setup.rules[b].skill.title)
	for slot in Setup.SLOTS:
		var id: String = data.skills[slot]
		var choices := keys.filter(func(key): return key == id or key not in data.skills)
		var names := [EMPTY]+choices.map(func(key): return setup.rules[key].skill.title)
		var x := 694+floori(slot/4.0)*275
		var y := 417+(slot%4)*44
		caption(inspector,str(slot+1),Rect2(x,y,22,36),MUTED)
		var picker := _picker(inspector,"Skill%d" % slot,x+23,y,203,names,choices.find(id)+1,func(i):
			data.skills[slot] = choices[i-1] if i else ""
			_refresh()
		)
		picker.tooltip_text = setup.restriction(data,id)
		if picker.tooltip_text:
			picker.add_theme_color_override("font_color",ROSE)
		var up := button(inspector,"Promote%d" % slot,"↑",Rect2(x+231,y,32,36),_promote.bind(slot))
		up.disabled = slot == 0 or id.is_empty()
		up.tooltip_text = "Move this skill ahead of the previous priority."
	_flag(data,"invincible","Invincible",694,145)
	_flag(data,"unlimited","Infinite resources",849,196)
	_flag(data,"instant","No cooldowns",1055,180)


func _quick_test() -> void:
	if battle or report or quick.disabled: return
	editor.hide()
	report = QuickTest.new()
	report.position = editor.position
	report.finished.connect(func(result): last_test = result)
	report.closed.connect(_close_report)
	add_child(report)
	report.run(setup,last_test)
	queue_redraw()


func _close_report(watch := false) -> void:
	remove_child(report)
	report.queue_free()
	report = null
	editor.show()
	queue_redraw()
	if watch: _start()


func _start(inspect := false) -> void:
	if battle or launch.disabled: return
	editor.hide()
	if inspect:
		battle = preload("res://app/dev/ai_panel.gd").new()
		battle.setup = setup
		battle.selected = selected + (setup.teams[0].size() if side else 0)
		battle.closed.connect(_return_to_setup)
		battle.tools_requested.connect(closed.emit)
		_layout()
		add_child(battle)
		return
	battle = BATTLE.instantiate()
	battle.encounter = setup.snapshot()
	battle.preview_arena = setup.arenas[setup.arena]
	battle.battle_created.connect(setup.apply)
	battle.open_menu.connect(_return_to_setup)
	battle.edit_party.connect(_return_to_setup)
	_layout()
	add_child(battle)
	battle.get_node("Controls/Menu").hide()
	battle.get_node("Controls").alignment = BoxContainer.ALIGNMENT_END
	battle.get_node("Controls/Party").text = "Setup"


func _return_to_setup() -> void:
	remove_child(battle)
	battle.queue_free()
	battle = null
	editor.show()
	_layout()


func _unhandled_input(event: InputEvent) -> void:
	if not battle and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if report:
			_close_report()
		else:
			closed.emit()
