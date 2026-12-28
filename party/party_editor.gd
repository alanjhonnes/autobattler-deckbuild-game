extends "res://app/screen.gd"

signal play
signal back
signal changed
signal selected(hero: String)

const Rows = preload("res://party/attribute_rows.gd")
const Setup = preload("res://party/party_setup.gd")
const Actor = preload("res://combat/view/pixel_actor.gd")
const Library = preload("res://party/skill_library.gd")
const FILTERS := ["All","Available","Produces","Exploits","Consumes","Support"]
var setup: Setup
var active: String
var save_error := false
const Inspect = preload("res://app/inspect.gd")
const WeaponPicker = preload("res://party/weapon_picker.gd")
var tips := Inspect.new()
var search: LineEdit
var filter := 0
var notice := ""
var resetting := false
var library: Control
var scroll: ScrollContainer


var build_extra := 0.
var skill_left := 835.
var skill_width := 381.
var columns := 1
var opening_y := 677.


func _layout() -> void:
	fit_screen(864,1360)
	build_extra = minf(180.,(size.x-1280)*.36)
	skill_left = 835+build_extra
	opening_y = size.y-125
	var room := size.x-skill_left-45
	columns = 2 if room>=812 else 1
	skill_width = floorf((room-19)/columns)
	scroll.position.x = skill_left
	scroll.size = Vector2(room,size.y-296)
	library.custom_minimum_size.x = skill_width*columns
	search.position.x = skill_left
	search.size.x = room-136
	$Filter.position.x = size.x-172
	$Reset.position.x = size.x-426
	$Start.position.x = size.x-262
	$Encounter.size.x = minf(420.,size.x-1006)
	_refresh()


func _ready() -> void:
	add_child(tips)
	scroll = ScrollContainer.new()
	scroll.name = "Library"
	scroll.position = Vector2(835,220)
	scroll.size = Vector2(400,504)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	library = Control.new()
	library.name = "Skills"
	library.custom_minimum_size.x = 381
	scroll.add_child(library)
	var picker := OptionButton.new()
	picker.name = "Encounter"
	picker.position = Vector2(552,32)
	picker.size = Vector2(274,46)
	for fight in setup.encounters:
		picker.add_item(fight.title)
	picker.select(setup.encounter_index)
	style(picker)
	picker.item_selected.connect(_encounter)
	add_child(picker)
	var levels := OptionButton.new()
	levels.name = "Level"
	levels.position = Vector2(348,32)
	levels.size = Vector2(119,46)
	for i in Setup.TABLE.max_level:
		levels.add_item("Lv. %d" % (i+1))
	levels.select(setup.level-1)
	style(levels)
	Inspect.hint(levels,"Starting level","Lowering it refunds allocations over budget.")
	levels.item_selected.connect(func(i):
		setup.set_level(i+1)
		_save("Starting level %d   ·   Allocations over budget are refunded." % setup.level))
	add_child(levels)
	button(self,"Back","‹   Main menu",Rect2(28,32,142,46),back.emit)
	button(self,"Reset","Reset party",Rect2(854,32,146,46),_reset)
	button(self,"Start","Start route    →",Rect2(1018,27,234,56),play.emit,true)
	search = LineEdit.new()
	search.name = "Search"
	search.position = Vector2(835,166)
	search.size = Vector2(264,43)
	search.placeholder_text = "Search skills or effects"
	search.clear_button_enabled = true
	var search_box := frame(DEEP,EDGE)
	search_box.content_margin_left = 10
	search.add_theme_stylebox_override("normal",search_box)
	search.add_theme_constant_override("minimum_character_width",10)
	add_child(search)
	search.text_changed.connect(func(_value): _filter(filter))
	var options := OptionButton.new()
	options.name = "Filter"
	for entry in FILTERS:
		options.add_item(entry)
	options.position = Vector2(1108,166)
	options.size = Vector2(126,43)
	style(options)
	options.item_selected.connect(_filter)
	add_child(options)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _encounter(index: int) -> void:
	setup.encounter_index = index
	setup.opening_focus = -1
	_save("First encounter changed to " + setup.encounters[index].title + ".")


func _opening_focus(index: int) -> void:
	setup.opening_focus = index - 1
	_save("Click an enemy during battle to change or clear focus.")


func _filter(index: int) -> void:
	filter = index
	scroll.scroll_vertical = 0
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if search.has_focus():
			search.release_focus()
		else:
			back.emit()


func _reset() -> void:
	if not resetting:
		resetting = true
		$Reset.text = "Confirm reset"
		notice = "Press Confirm reset to restore all starting loadouts and formation."
		queue_redraw()
		return
	setup.reset()
	$Level.select(0)
	search.clear()
	filter = 0
	$Filter.select(0)
	_save("Starting party restored.")
	_pick(setup.formation[0])


func _save(message: String) -> void:
	notice = message
	changed.emit()
	_refresh()


func _move_member(index: int, offset: int) -> void:
	var hero := setup.formation[index]
	setup.formation.remove_at(index)
	setup.formation.insert(index+offset,hero)
	var names := PackedStringArray(setup.formation.map(func(id): return setup.hero_name(id)))
	_save("Front   ·   %s      /      Rear   ·   %s" % [names[0], ", ".join(names.slice(1))])


func _pick(hero: String) -> void:
	active = hero
	scroll.scroll_vertical = 0
	selected.emit(hero)
	notice = ""
	_refresh()


func _equip(id: StringName, hero: String, index := -1) -> void:
	var reason := setup.restriction(hero,id)
	if reason:
		get_node("/root/Feedback").play("reject")
		notice = reason
		queue_redraw()
		return
	if setup.equip(hero,id,index):
		active = hero
		selected.emit(hero)
		_save("%s   ·   %s is now priority %d." % [setup.hero_name(hero), setup.rules[id].skill.title,setup.bars[hero].find(id)+1])


func _toggle(id: StringName) -> void:
	if setup.owner(id) == active:
		setup.unequip(id)
		_save("%s removed from %s." % [setup.rules[id].skill.title,setup.hero_name(active)])
	else:
		_equip(id,active)


func _drag(_point: Vector2, id: StringName) -> Variant:
	var preview := Label.new()
	preview.text = setup.rules[id].skill.title
	preview.add_theme_color_override("font_color",GOLD)
	preview.add_theme_constant_override("outline_size",6)
	set_drag_preview(preview)
	return id


func _can_drop(_point: Vector2, data: Variant, hero: String) -> bool:
	return data is StringName and setup.restriction(hero,data).is_empty()


func _drop(_point: Vector2, data: Variant, hero: String, index: int) -> void:
	_equip(data,hero,index)


func _wire(item: Button, id: StringName, hero: String, index := -1) -> void:
	var drag := Callable()
	if not id.is_empty():
		drag = _drag.bind(id)
		var build := setup.builds[active]
		var rule := setup.rules[id]
		var owner := setup.owner(id)
		var equipped := "Equipped by " + setup.hero_name(owner) if owner else ""
		var data := Inspect.Content.describe(build.tuned(rule.skill),build.configure(setup.roster[active]),rule,id in setup.reserved,equipped)
		data.side = true
		Inspect.bind(item,data)
	item.set_drag_forwarding(drag,_can_drop.bind(hero),_drop.bind(hero,index))


func _icon(item: Button, id: StringName, center: Vector2) -> void:
	Library.icon(item,setup.rules[id].skill,center,.85 if center.x<40 else 1.)


func _refresh() -> void:
	resetting = false
	$Reset.text = "Reset party"
	for node in $Items.get_children():
		$Items.remove_child(node)
		node.queue_free()
	var fight := setup.encounters[setup.encounter_index]
	_scout(fight)
	if fight.enemies.size() > 1:
		var focus := OptionButton.new()
		focus.name = "OpeningFocus"
		focus.position = Vector2(46,opening_y)
		focus.size = Vector2(286,39)
		focus.add_item("Opening focus   ·   Auto")
		for i in fight.enemies.size():
			focus.add_item("Opening focus   ·   " + fight.enemy_name(i))
		focus.select(setup.opening_focus + 1)
		style(focus)
		focus.item_selected.connect(_opening_focus)
		$Items.add_child(focus)
	for i in setup.formation.size():
		_member(i)
	_profession_controls()
	for i in setup.limit():
		_slot(i)
	_library()
	queue_redraw()



func _scout(fight: EncounterDefinition) -> void:
	var count := fight.enemies.size()
	var foot := opening_y-12 if count>1 else size.y-99
	var room := foot-601-fight.preview(setup.level).count("\n")*22
	if room < 40:
		return
	for i in count:
		var enemy := fight.enemies[i]
		if not enemy.appearance:
			continue
		var portrait := Actor.new()
		portrait.profile = enemy.appearance
		portrait.weapon = enemy.equipment
		portrait.enemy = true
		portrait.scale = Vector2.ONE*minf(.63,minf(room/210.,272./count/192.))
		portrait.position = Vector2(46+286*(i+.5)/count,foot)
		$Items.add_child(portrait)


func _member(index: int) -> void:
	var hero := setup.formation[index]
	var data := setup.builds[hero].configure(setup.roster[hero])
	var stats := CombatantState.Stats.new(data)
	var tint := data.appearance.tint
	var item := button($Items,hero,"",Rect2(46,166+index*110,242,101),_pick.bind(hero))
	style(item,false,active == hero)
	var actor := Actor.new()
	actor.profile = data.appearance
	actor.weapon = data.equipment
	actor.scale = Vector2.ONE*.44
	actor.position = Vector2(34,85)
	item.add_child(actor)
	caption(item,"FRONT" if index==0 else "REAR  %d" % index,Rect2(80,4,155,20),tint,13)
	caption(item,setup.hero_name(hero),Rect2(79,22,150,30),IVORY,23,true)
	var values := UnitStats.vitals(stats)
	UnitStats.row(item,{"Health":values.Health,"Armor":values.Armor},Rect2(78,45,0,17),12,6)
	UnitStats.row(item,{"Energy":values.Energy,"Energy regeneration":values["Energy regeneration"]},Rect2(78,61,0,17),12,6)
	var secondary := setup.builds[hero].secondary
	var role := secondary.title if secondary else "No secondary"
	caption(item,"%s   ·   %d/%d" % [role,setup.bars[hero].size(),setup.limit()],Rect2(80,75,156,20),tint,13)
	_wire(item,&"",hero)
	for offset in [-1,1]:
		var up: bool = offset < 0
		var rect := Rect2(294,item.position.y + (0 if up else 53),38,48)
		var control := button($Items,("Earlier" if up else "Later")+str(index),"↑" if up else "↓",rect,_move_member.bind(index,offset))
		control.disabled = index+offset < 0 or index+offset >= setup.formation.size()
		Inspect.hint(control,"Move " + setup.hero_name(hero) + (" forward" if up else " back"))


func _profession_width() -> float:
	return floorf((390+build_extra-184)*.5)


func _profession_controls() -> void:
	var build := setup.builds[active]
	var span := _profession_width()
	var primary := OptionButton.new()
	primary.name = "Primary"
	primary.position = Vector2(386,148)
	primary.size = Vector2(span,36)
	primary.add_theme_font_size_override("font_size",14)
	for option in setup.catalog.professions:
		if not setup.templates.has(option.id):
			continue
		var index := primary.item_count
		primary.add_item(option.title)
		primary.set_item_metadata(index,option.id)
		if option.id == build.primary.id:
			primary.select(index)
	style(primary)
	Inspect.hint(primary,"Primary profession","Changes stats, appearance and default weapon. Keeps compatible skills and refunds unavailable ranks. Locked after departure.")
	primary.item_selected.connect(_primary.bind(primary))
	$Items.add_child(primary)
	var picker := OptionButton.new()
	picker.name = "Secondary"
	picker.position = Vector2(392+span,148)
	picker.size = Vector2(span,36)
	picker.add_theme_font_size_override("font_size",14)
	picker.add_item("None")
	picker.set_item_metadata(0,"")
	for option in setup.catalog.professions:
		if option.id == build.primary.id:
			continue
		var index := picker.item_count
		picker.add_item(option.title)
		picker.set_item_metadata(index,option.id)
		if build.secondary == option:
			picker.select(index)
	style(picker)
	Inspect.hint(picker,"Secondary profession","Changing secondary refunds its points and returns incompatible skills to the pool.")
	picker.item_selected.connect(_secondary.bind(picker))
	$Items.add_child(picker)
	var weapons := WeaponPicker.new()
	weapons.name = "Weapon"
	weapons.position = Vector2(398+2*span,148)
	weapons.size = Vector2(172,36)
	weapons.add_theme_font_size_override("font_size",13)
	weapons.configure(build,style)
	style(weapons)
	weapons.item_selected.connect(_weapon.bind(weapons))
	$Items.add_child(weapons)
	var rows := Rows.draw_rows(self,$Items,build,Vector2(386,455),_adjust,build_extra)
	var y := 466 + 32 * rows
	var selection := preload("res://party/passive_picker.gd").new(setup, active, _passive_changed)
	selection.position = Vector2(470, y)
	selection.size = Vector2(306 + build_extra, 34)
	style(selection)
	$Items.add_child(selection)
	caption($Items, "Passive", Rect2(386, y, 82, 34), GOLD, 16)
	y += 46
	if y+50 < size.y-71:
		caption($Items,"Equipped skill effects",Rect2(386,y,330,26),GOLD,16)
		y += 32
		var bar: Array = setup.bars[active]
		if bar.is_empty():
			caption($Items,"Equip a skill from the library to preview its effects.",Rect2(386,y,390+build_extra,24),MUTED,14)
		for id in bar:
			if y+25>size.y-71:
				break
			var skill: SkillDefinition = build.tuned(setup.rules[id].skill)
			caption($Items,skill.title,Rect2(386,y,145,24),IVORY,14)
			var detail := Rows.description(skill)
			if detail.is_empty():
				detail = Inspect.Content.summary(skill,setup.rules[id])
			var line := caption($Items,detail,Rect2(531,y,245+build_extra,24),MINT,14)
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			y += 26


func _passive_changed() -> void:
	var passive := setup.builds[active].primary.passive
	_save(passive.title + "   ·   " + passive.describe() if setup.passive_slots.has(active) else "Passive returned to the pool.")


func _adjust(key: String, step: int) -> void:
	if setup.builds[active].adjust(key,step):
		_save(key + " updated. Hover a skill to check its effects.")


func _weapon(index: int, picker: WeaponPicker) -> void:
	var before: Array = setup.bars[active].duplicate()
	if setup.set_weapon(active,picker.get_item_id(index)):
		_build_changed(before)


func _primary(index: int, picker: OptionButton) -> void:
	var before: Array = setup.bars[active].duplicate()
	var points := setup.builds[active].remaining()
	if setup.set_primary(active,picker.get_item_metadata(index)):
		_build_changed(before,"%s   ·   %d points refunded   ·   " % [setup.hero_name(active),setup.builds[active].remaining()-points])


func _secondary(index: int, picker: OptionButton) -> void:
	var before: Array = setup.bars[active].duplicate()
	if setup.set_secondary(active,picker.get_item_metadata(index)):
		_build_changed(before)


func _build_changed(before: Array, prefix := "") -> void:
	var returned := PackedStringArray()
	for id in before:
		if not setup.owner(id):
			returned.append(setup.rules[id].skill.title)
	search.clear()
	filter = 0
	$Filter.select(0)
	scroll.scroll_vertical = 0
	_save(prefix + ("Returned to pool   ·   " + ", ".join(returned) if returned else "%s equipped   ·   %.2fs attack time" % [setup.builds[active].equipped.title,setup.builds[active].stats_for(setup.roster[active]).weapon_time()]))


func _manual(id: StringName) -> void:
	setup.toggle_manual(id)
	_save(setup.rules[id].skill.title + (" is reserved for manual use." if id in setup.reserved else " is available to the AI."))


func _focus_slot(index: int) -> void:
	$Items.get_node("Slot%d" % index).grab_focus()


func _slot(index: int) -> void:
	var y := 191 + index*47
	var bar: Array = setup.bars[active]
	var empty := index >= bar.size()
	var id: StringName = &"" if empty else bar[index]
	var item := button($Items,"Slot%d" % index,"",Rect2(386,y,(390 if empty else 182)+build_extra,43),search.grab_focus if empty else _focus_slot.bind(index))
	_wire(item,id,active,index)
	caption(item,str(index+1),Rect2(11,0,21,43),MUTED)
	if empty:
		caption(item,"Empty slot",Rect2(43,0,220,43),MUTED)
		return
	_icon(item,id,Vector2(45,22))
	caption(item,setup.rules[id].skill.title,Rect2(71,0,111+build_extra,43),IVORY,15)
	var manual := id in setup.reserved
	var mode := button($Items,"Mode"+str(index),"Manual" if manual else "Auto",Rect2(574+build_extra,y,70,43),_manual.bind(id))
	mode.add_theme_font_size_override("font_size",14)
	style(mode,false,manual)
	Inspect.hint(mode,"Allow automatic use" if manual else "Reserve for manual use")
	for i in 3:
		var offset := -1 if i == 0 else 1
		var action := _toggle.bind(id) if i == 2 else _equip.bind(id,active,index+offset)
		var control := button($Items,["Up","Down","Remove"][i]+str(index),["↑","↓","×"][i],Rect2(650+build_extra+i*44,y,39,43),action)
		control.disabled = i != 2 and (index+offset < 0 or index+offset >= bar.size())
		Inspect.hint(control,["Move up","Move down","Unequip"][i])


func _library() -> void:
	for node in library.get_children():
		library.remove_child(node)
		node.queue_free()
	var row := 0
	var secondary := setup.builds[active].secondary
	var ids := setup.rules.keys()
	var primary := setup.builds[active].primary
	var starters := ids.filter(func(id): return setup.rules[id].skill.profession == primary)
	ids = starters + ids.filter(func(id): return id not in starters)
	if secondary:
		var preferred := ids.filter(func(id): return setup.rules[id].skill.profession == secondary)
		ids = preferred + ids.filter(func(id): return id not in preferred)
	for id in ids:
		var skill := setup.rules[id].skill
		var reason := setup.restriction(active,id)
		var holder := setup.owner(id)
		if filter == 1 and (reason or holder):
			continue
		var description := Inspect.Content.summary(setup.builds[active].tuned(skill),setup.rules[id])
		if not Library.matches(skill,description,search.text,Library.Filter.ALL if filter <= 1 else filter-1):
			continue
		var rect := Rect2((row%columns)*skill_width,floori(float(row)/columns)*46,skill_width-7,43)
		var item := Library.row(self,library,"Skill_"+str(id),rect,_toggle.bind(id),skill,description)
		_wire(item,id,active)
		var tag := reason if reason else ("Remove" if holder == active else ("Move here" if holder else "+ Equip"))
		var pill := caption(item,tag,Rect2(skill_width-202,0,184,21),MUTED if reason else (GOLD if holder else MINT),14)
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if reason:
			item.mouse_default_cursor_shape = CURSOR_FORBIDDEN
		elif holder:
			style(item,false,holder == active)
		row += 1
	library.custom_minimum_size.y = ceilf(float(row)/columns)*46
	if row == 0:
		caption(library,"No matches. Try another filter or search.",Rect2(5,10,370,35),MUTED)


func _draw() -> void:
	box(0,0,size.x,size.y,Color("0b1220"))
	box(0,0,size.x,108,DEEP)
	label(186,64,"Party setup",26,IVORY,true)
	label(480,61,"Start at",15,GOLD)
	for span in [Vector2(28,322),Vector2(368,427+build_extra),Vector2(skill_left-19,size.x-skill_left-9)]:
		draw_style_box(frame(PANEL,EDGE),Rect2(span.x,116,span.y,size.y-187))
	label(46,151,"Formation",21,IVORY,true)
	label(46,533,"Front takes enemy attacks first.",16,MUTED)
	label(46,507,"%d fights   ·   Camp every %d" % [Setup.TABLE.length, Setup.TABLE.camp_interval],15,GOLD)
	box(46,555,286,1,EDGE)
	var fight := setup.encounters[setup.encounter_index]
	label(46,579,fight.title.to_upper(),15,PURPLE)
	var lines := fight.preview(setup.level).split("\n")
	for i in lines.size():
		label(46,605+i*22,lines[i],15,IVORY if i < 2 else MINT)
	var span := _profession_width()
	label(386,139,"Primary",15,GOLD,true)
	label(392+span,139,"Secondary",15,IVORY,true)
	label(398+2*span,139,"Weapon",15,IVORY,true)
	UnitStats.draw(self,"Attack time",511+2*span,124,18)
	label(512+2*span,139,"%.2fs" % setup.builds[active].stats_for(setup.roster[active]).weapon_time(),13,MINT,false,58,HORIZONTAL_ALIGNMENT_RIGHT)

	label(386,447,"Attributes   ·   %d points left" % setup.builds[active].remaining(),16,GOLD)
	label(618+build_extra,446,"Secondary in blue",14,BLUE)

	label(skill_left,151,"Skill library",21,IVORY,true)
	label(size.x-218,149,"One copy per skill",14,MUTED,false,172,HORIZONTAL_ALIGNMENT_RIGHT)
	var hint := "Select a hero, then click a skill to equip or remove it. Drag a skill to a hero to transfer it."
	if notice:
		hint = notice
	if save_error:
		hint = "Could not save. Changes last for this session."
	label(32,size.y-29,hint,16,IVORY if not notice else GOLD,false,size.x-265)
	label(size.x-220,size.y-29,"Esc    /    Main menu",15,MUTED,false,190,HORIZONTAL_ALIGNMENT_RIGHT)
