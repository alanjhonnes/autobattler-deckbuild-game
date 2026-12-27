extends "res://app/expedition/screen.gd"

const Setup = preload("res://party/party_setup.gd")
const Rows = preload("res://party/attribute_rows.gd")
const PassivePicker = preload("res://party/passive_picker.gd")

var setup: Setup
var hero: String
var unit: CombatantDefinition
var build_data: Setup.Build
var camping: bool
var pool: VBoxContainer
var pool_view: ScrollContainer
var pool_total: Label

func build() -> void:
	setup = game.party.setup
	camping = game.phase=="camp"
	if flow.inspected not in setup.formation:
		flow.inspected = game.party.active[0]
	hero = flow.inspected
	build_data = setup.builds[hero]
	unit = build_data.configure(setup.roster[hero])
	unit.title = setup.hero_name(hero)
	backdrop()
	header("Camp" if camping else "Party","Camp" if camping else "Party")
	caption(self,"Party level %d" % setup.level,Rect2(margin+293,15,190,26),PAPER,16)
	caption(self,"%d XP" % game.party.xp,Rect2(margin+293,40,190,23),MINT,14)
	var note := "Rested   ·   Full health and energy" if camping else "Swap active heroes at camp"
	caption(self,note,Rect2(margin+463,20,355,40),MINT if camping else SUBTLE,15)
	action(self,"Return","Leave camp" if camping else "Back to atlas",Rect2(right-332,19,178,42),flow._back,true)
	var w := floorf(span*0.224)
	var middle := floorf(span*0.40)
	var x := margin+w+GAP
	_roster(plate(self,Rect2(margin,TOP,w,height)))
	_editor(plate(self,Rect2(x,TOP,middle,height)))
	x += middle+GAP
	_shared(plate(self,Rect2(x,TOP,right-x,height)))

func _roster(panel: Control) -> void:
	var active := game.party.active
	var swap := camping and hero not in active
	var width := panel.size.x-2*PAD
	var footer := height-204 if swap else height-96
	section(panel,"Company",17,"%d active" % active.size())
	var view := scroll_area(panel,"Roster",Rect2(PAD,63,width+10,footer-78))
	var list := column(view,9)
	for id in active:
		_member(list,id,width)
	var reserves := setup.formation.filter(func(id): return id not in active)
	var label := text_line(list,"Reserves   ·   %d" % reserves.size(),GOLD,17,true)
	label.custom_minimum_size.y = 38
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	for id in reserves:
		_member(list,id,width)
	if not reserves:
		text_line(list,"After three active heroes, new recruits join the reserves.",SUBTLE,14)
	view.set_deferred("scroll_vertical",flow.scroll)
	view.get_v_scroll_bar().value_changed.connect(func(v): flow.scroll = int(v))
	rule(panel,footer)
	if swap:
		caption(panel,"Replace an active hero",Rect2(PAD,footer+10,width,32),GOLD,16)
		for i in active.size():
			var id := active[i]
			action(panel,"Swap%d" % i,setup.hero_name(id),Rect2(PAD,footer+48+46*i,width,40),flow._swap.bind(id))
	else:
		var note := "Select a reserve to swap them into the party." if camping else "Reserves share the party’s level and contribute their skills."
		paragraph(panel,note,Rect2(PAD,footer+16,width,68),SUBTLE,14)

func _member(list: VBoxContainer, id: String, w: float) -> void:
	var actor := setup.builds[id].configure(setup.roster[id])
	var stats := CombatantState.Stats.new(actor)
	var vital: Array = game.party.vitals.get(id,[stats.max_health,stats.max_energy,0])
	var hp := mini(vital[0],stats.max_health)
	var en := mini(vital[1],stats.max_energy)
	var item := action(list,"Hero"+str(setup.formation.find(id)),"",Rect2(),flow._inspect.bind(id),false,id==hero)
	item.accessibility_name = "%s, %d of %d health, %d energy" % [setup.hero_name(id),hp,stats.max_health,en]
	item.custom_minimum_size.y = 99
	portrait(item,actor,Vector2(41,68),0.35)
	build_icon(item,Icons.profession(actor.primary.id),Rect2(9,72,24,24))
	if actor.secondary:
		build_icon(item,Icons.profession(actor.secondary.id),Rect2(32,72,24,24))
	build_icon(item,Icons.weapon(actor.equipment),Rect2(55,72,24,24))
	var meters := w-102
	caption(item,setup.hero_name(id),Rect2(87,6,meters,27),GOLD if id==hero else PAPER,17)
	UnitStats.icon(item,"Health",Vector2(85,35),19)
	caption(item,"%d / %d HP" % [hp,stats.max_health],Rect2(107,34,meters-20,22),IVORY,13)
	_meter(item,Rect2(87,57,meters,5),hp,stats.max_health,ROSE if hp<=stats.max_health*0.3 else MINT)
	UnitStats.icon(item,"Energy",Vector2(85,64),19)
	caption(item,"%d / %d EN" % [en,stats.max_energy],Rect2(107,64,meters-20,21),SUBTLE,13)
	_meter(item,Rect2(87,85,meters,4),en,stats.max_energy,BLUE)

func _meter(item: Control, bounds: Rect2, value: int, maximum: int, color: Color) -> void:
	fill(item,bounds,FIELD)
	bounds.size.x *= float(value)/maxi(1,maximum)
	fill(item,bounds,color)

func _editor(panel: Control) -> void:
	var w := panel.size.x-2*PAD
	var half := (w-12)*0.5
	section(panel,unit.title,17,"Active" if hero in game.party.active else "Reserve",MINT)
	caption(panel,"Secondary profession",Rect2(PAD,57,half,22),SUBTLE,14)
	caption(panel,"Weapon",Rect2(PAD+half+12,57,half,22),SUBTLE,14)
	var schools := ["None"]
	for id in Run.CLASSES:
		if id != String(build_data.primary.id) and (id in game.training or (build_data.secondary and id==build_data.secondary.id) or ("Cross-training" in game.profile and id in Run.STARTERS)):
			schools.append(id)
	var current := String(build_data.secondary.id) if build_data.secondary else "None"
	var school := picker(panel,"School",schools,current,Rect2(PAD,84,half,39),flow._secondary)
	if school.disabled:
		school.tooltip_text = "Find training or unlock Cross-training to choose a secondary profession."
	weapon_picker(panel,build_data,Rect2(PAD+half+12,84,half,39),flow._weapon)
	base_stats(panel,unit,134)
	var attributes: bool = flow.attributes
	var skills := "Skills   %d / %d" % [setup.bars[hero].size(),setup.limit()]
	var ranks := "Attributes   ·   %d pts" % build_data.remaining()
	action(panel,"Skills",skills,Rect2(PAD,199,half,39),_tab.bind(false),false,not attributes)
	action(panel,"Attributes",ranks,Rect2(PAD+half+12,199,half,39),_tab.bind(true),false,attributes)
	var area := scroll_area(panel,"Build",Rect2(PAD,253,w+11,height-270))
	var list := column(area,8)
	if attributes:
		_attributes(list,w)
	else:
		_priority(list,w)
	_passive(list,w)

func _tab(attributes: bool) -> void:
	flow.attributes = attributes
	flow._render()
	enter(flow.ui,"tab")

func _attributes(list: VBoxContainer, width: float) -> void:
	text_line(list,"Spend points to improve your build. Refund ranks at any time.",SUBTLE,14)
	var table := Control.new()
	list.add_child(table)
	var rows := Rows.draw_rows(self,table,build_data,Vector2(0,3),flow._rank,width-389)
	table.custom_minimum_size.y = 32*rows+5
	for button in table.get_children():
		if button is Button:
			dress(button)
	if build_data.secondary:
		text_line(list,"Secondary attributes appear in blue.",BLUE,14)

func _priority(list: VBoxContainer, w: float) -> void:
	var bar: Array = setup.bars[hero]
	if bar.is_empty():
		text_line(list,"This hero uses basic attacks. Equip skills from the shared pool.",SUBTLE)
		return
	text_line(list,"Auto skills run in order. Manual skills wait for your command.",SUBTLE,14)
	for i in bar.size():
		var key: StringName = bar[i]
		var ability := setup.rules[key]
		var skill := build_data.tuned(ability.skill)
		var manual := key in setup.reserved
		var row := Control.new()
		row.name = "Slot%d" % i
		row.custom_minimum_size.y = 44
		list.add_child(row)
		caption(row,str(i+1),Rect2(0,0,21,44),SUBTLE,14)
		skill_icon(row,skill,Vector2(43,22),39)
		caption(row,skill.title,Rect2(74,0,w-281,23),PAPER,15).clip_text = true
		var info := Details.describe(skill,unit,ability,manual,unit.title)
		Details.SkillStats.summary(row,info.metrics,Vector2(72,23))
		Inspect.bind(row,info)
		var mode := action(row,"Mode","Manual" if manual else "Auto",Rect2(w-201,4,77,36),flow._manual.bind(key),false,manual)
		mode.tooltip_text = "Switch to automatic use" if manual else "Reserve for manual use"
		for step in [-1,1]:
			var nameplate := "Up" if step<0 else "Down"
			var x := w-118 if step<0 else w-77
			var btn := icon_action(row,nameplate,nameplate,Rect2(x,4,35,36),flow._move.bind(key,i+step),"Move "+nameplate.to_lower()+" in priority",16)
			btn.disabled = i+step<0 or i+step>=bar.size()
			if btn.disabled:
				btn.modulate.a = 0.47
				btn.mouse_default_cursor_shape = CURSOR_ARROW
		icon_action(row,"Remove","Close",Rect2(w-36,4,35,36),flow._remove.bind(key),"Return to shared skills",15)

func _passive(list: VBoxContainer, w: float) -> void:
	var line := Control.new()
	line.custom_minimum_size.y = 15
	list.add_child(line)
	fill(line,Rect2(0,9,w,1),RIM)
	var passive := setup.equipped_passive(hero)
	if not passive:
		passive = build_data.primary.passive
	if setup.passive_options(hero).size()==1:
		text_line(list,"Passive   ·   " + passive.title,GOLD,16)
		text_line(list,"Defeat a guardian to unlock this passive.",SUBTLE,14)
	else:
		var row := Control.new()
		row.custom_minimum_size.y = 52
		list.add_child(row)
		Details.SkillStats.icon(row,"Passive",Vector2(0,15),22)
		caption(row,"Passive",Rect2(24,0,63,52),GOLD,15)
		var item := PassivePicker.new(setup,hero,flow._save)
		item.clip_text = true
		style_picker(item)
		var schools := setup.passive_options(hero).map(func(copy): return String(setup.passive_pool.get(copy,"")))
		passive_style(item,schools)
		place(row,item,Rect2(87,0,w-87,52))
	text_line(list,passive.describe(),SUBTLE,14)

func _shared(panel: Control) -> void:
	var width := panel.size.x-2*PAD
	section(panel,"Shared skills",17)
	pool_total = ending(panel,"",Rect2(PAD,17,width,32),MINT,14)
	paragraph(panel,"Transferring a skill removes it from its owner. Its cooldown follows it.",Rect2(PAD,61,width,58),SUBTLE,14)
	var search := input(panel,"Search",flow.search,Rect2(PAD,119,width-114,40))
	search.placeholder_text = "Find a skill or hero"
	search.clear_button_enabled = true
	search.text_changed.connect(func(value):
		flow.search = value
		_refresh())
	var toggle := action(panel,"Compatible","Usable",Rect2(PAD+width-104,119,104,40),_filter,false,flow.compatible)
	toggle.tooltip_text = "Show only skills this hero can equip"
	pool_view = scroll_area(panel,"Pool",Rect2(PAD,176,width+10,height-198))
	pool = column(pool_view,8)
	_refresh()
	pool_view.set_deferred("scroll_vertical",flow.loadout_scroll)
	pool_view.get_v_scroll_bar().value_changed.connect(func(v): flow.loadout_scroll = int(v))

func _filter() -> void:
	flow.compatible = not flow.compatible
	dress(find_child("Compatible",true,false),false,flow.compatible)
	_refresh()

func _refresh() -> void:
	empty(pool)
	pool_view.scroll_vertical = 0
	var free := []
	var held := []
	var locked := []
	var query: String = flow.search.strip_edges()
	var total := 0
	for key in setup.rules:
		var owner := setup.owner(key)
		if owner==hero:
			continue
		total += 1
		var source := setup.hero_name(owner) if owner else "Unassigned"
		var skill := setup.rules[key].skill
		if query and (skill.title+" "+source).findn(query)<0:
			continue
		if setup.restriction(hero,key):
			if not flow.compatible:
				locked.append(key)
		elif owner:
			held.append(key)
		else:
			free.append(key)
	pool_total.text = "%d shown" % (free.size()+held.size()+locked.size())
	if free or held or locked:
		for key in free+held+locked:
			_offer(key)
		return
	var w := pool_view.size.x-10
	var blank := Control.new()
	blank.custom_minimum_size.y = 195
	pool.add_child(blank)
	emblem(blank,"Legacy",Vector2(w/2,63),49,BRASS)
	centered(blank,"No matching skills" if total else "No spare skills",Rect2(0,102,w,32),IVORY,20,true)
	var message := "Try another search or show all skills." if total else "Recruit heroes or earn skills on the atlas to expand the shared pool."
	paragraph(blank,message,Rect2(12,145,w-24,64),SUBTLE,14).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _offer(key: StringName) -> void:
	var rule_data := setup.rules[key]
	var skill := rule_data.skill
	var owner := setup.owner(key)
	var reason := setup.restriction(hero,key)
	var source := setup.hero_name(owner) if owner else "Unassigned"
	var w := pool_view.size.x-10
	var h := 86 if reason else 66
	var item := action(pool,"Copy"+String(key),"",Rect2(),flow._equip.bind(key))
	item.custom_minimum_size.y = h
	item.accessibility_name = "%s, %s, %s" % [skill.title,source,reason if reason else "Equip"]
	item.disabled = not reason.is_empty()
	dress(item)
	skill_icon(item,skill,Vector2(33,33),42)
	caption(item,skill.title,Rect2(66,7,w-164,26),PAPER,16).clip_text = true
	caption(item,source,Rect2(66,33,w-157,24),SUBTLE if owner else MINT,14)
	if reason:
		caption(item,reason,Rect2(66,56,w-78,22),ROSE,13)
		emblem(item,"Lock",Vector2(w-20,31),18,MUTED)
	else:
		ending(item,"Transfer" if owner else "Equip",Rect2(w-99,11,89,43),GOLD,15)
	var info := Details.describe(build_data.tuned(skill),unit,rule_data,key in setup.reserved,source if owner else "")
	info.side = true
	Inspect.bind(item,info)
