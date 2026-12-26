extends "res://app/screen.gd"

const Run = preload("res://expedition/run.gd")
const Icons = preload("res://party/build_icons.gd")
const World = Run.World
const Emblem = preload("res://expedition/emblem.gd")
const Inspect = preload("res://app/inspect.gd")
const Details = preload("res://app/tooltip_content.gd")
const Actor = preload("res://combat/view/pixel_actor.gd")
const SkillIcon = preload("res://party/skill_icon.gd")
const Crossing = preload("res://combat/view/crossing.gd")
const NIGHT := Color("091321")
const SURFACE := Color("112033f9")
const FIELD := Color("0b1726")
const RIM := Color("344b63")
const BRASS := Color("8d7048")
const PAPER := Color("fff2d9")
const SUBTLE := Color("b2c4d5")
const TOP := 99.0
const GAP := 18.0
const PAD := 22.0

var game: Run
var flow: Control
var margin: float
var span: float
var right: float
var bottom: float
var height: float
var portraits: Array[Node2D] = []
var time := 0.0

func open(controller: Control, run: Run) -> void:
	flow = controller
	game = run
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	fit_screen(820,1320)
	span = minf(size.x-56,1650)
	margin = roundf((size.x-span)*0.5)
	right = margin+span
	bottom = size.y-26
	height = bottom-TOP
	add_child(Inspect.new())
	build()

func build() -> void:
	pass

func _process(delta: float) -> void:
	if portraits.is_empty() or not is_visible_in_tree():
		return
	time += delta
	for actor in portraits:
		if is_instance_valid(actor):
			actor.clock = time * 0.65
			actor.queue_redraw()

func place(parent: Node, child: Control, bounds: Rect2) -> void:
	child.position = bounds.position
	child.size = bounds.size
	parent.add_child(child)

func layer(parent: Node, bounds: Rect2) -> Control:
	var area := Control.new()
	area.mouse_filter = MOUSE_FILTER_IGNORE
	place(parent,area,bounds)
	return area

func fill(parent: Node, bounds: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	place(parent,rect,bounds)
	return rect

func fade(parent: Control, bounds: Rect2, colors: PackedColorArray, vertical := true) -> void:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = colors
	for i in colors.size():
		texture.gradient.set_offset(i,i/float(colors.size()-1))
	texture.width = 2 if vertical else 256
	texture.height = 256 if vertical else 2
	texture.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	place(parent,shade,bounds)

func landscape(parent: Control, bounds: Rect2, scale_factor: float, center_x: float, ground: float) -> Control:
	var area := layer(parent,bounds)
	area.clip_contents = true
	fill(area,Rect2(Vector2.ZERO,bounds.size),NIGHT)
	var scenery := Crossing.new()
	scenery.position = Vector2(minf(0,bounds.size.x*center_x - 642*scale_factor),ground - 352*scale_factor)
	scenery.scale = Vector2.ONE*scale_factor
	area.add_child(scenery)
	return area

func backdrop(strength := 0.21) -> void:
	var bounds := Rect2(Vector2.ZERO,size)
	var scenery := landscape(self,bounds,maxf(size.y/275.0,size.x/1220.0),0.58,size.y)
	scenery.modulate = Color(1,1,1,strength)
	fade(self,bounds,[Color(NIGHT,0.3),Color(NIGHT,0.16),Color(NIGHT,0.82)])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),NIGHT)

func header(title: String, symbol := "Compass", eyebrow := "EXPEDITION", allow_menu := true) -> void:
	var bar := layer(self,Rect2(0,0,size.x,80))
	fill(bar,Rect2(Vector2.ZERO,bar.size),Color("0a1423f2"))
	emblem(bar,symbol,Vector2(margin+23,40),45)
	caption(bar,eyebrow,Rect2(margin+60,9,355,22),GOLD,12)
	caption(bar,title,Rect2(margin+59,28,430,44),PAPER,29,true)
	fill(bar,Rect2(0,79,size.x,1),Color("455367"))
	fill(bar,Rect2(margin,79,46,1),GOLD)
	if allow_menu:
		var menu_button := action(bar,"Menu","Main menu",Rect2(right-140,19,140,42),flow.menu.emit)
		menu_button.add_theme_constant_override("h_separation",4)

func plate(parent: Node, bounds: Rect2, edge := RIM, color := SURFACE, radius := 7) -> Panel:
	var panel := Panel.new()
	var box := frame(color,edge,radius)
	box.shadow_color = Color("02081340")
	box.shadow_size = 6
	box.shadow_offset = Vector2(0,3)
	panel.add_theme_stylebox_override("panel",box)
	place(parent,panel,bounds)
	return panel

func emblem(parent: Node, symbol: String, center: Vector2, extent := 24.0, color := GOLD) -> Control:
	var icon := Emblem.new(symbol,color,extent)
	place(parent,icon,Rect2(center-Vector2.ONE*extent*0.5,Vector2.ONE*extent))
	return icon

func portrait(parent: Node, template: CombatantDefinition, ground: Vector2, factor: float, animated := false) -> Node2D:
	var actor := Actor.new()
	actor.profile = template.appearance
	actor.weapon = template.equipment
	actor.position = ground
	actor.scale = Vector2.ONE*factor
	parent.add_child(actor)
	if animated:
		portraits.append(actor)
	return actor

func skill_icon(parent: Node, skill: SkillDefinition, center: Vector2, extent := 38.0) -> void:
	var icon := SkillIcon.new()
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.visual = skill.visual
	icon.position = center
	icon.scale = Vector2.ONE*(extent/40)
	parent.add_child(icon)

func centered(parent: Node, value: String, bounds: Rect2, color := IVORY, px := 16, fancy := false) -> Label:
	var line := caption(parent,value,bounds,color,px,fancy)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return line

func ending(parent: Node, value: String, bounds: Rect2, color := IVORY, px := 16) -> Label:
	var line := caption(parent,value,bounds,color,px)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return line

func paragraph(parent: Node, value: String, bounds: Rect2, color := SUBTLE, px := 15) -> Label:
	return text_line(parent,value,color,px,false,bounds)

func section(parent: Control, value: String, y: float, note := "", color := GOLD) -> void:
	var width := parent.size.x-PAD*2
	caption(parent,value,Rect2(PAD,y,width,32),IVORY,22,true)
	if note:
		ending(parent,note,Rect2(PAD,y,width,32),color,14)

func rule(parent: Control, y: float, padding := PAD) -> void:
	fill(parent,Rect2(padding,y,parent.size.x-padding*2,1),RIM)

func dress(item: Button, primary := false, selected := false) -> void:
	var base := Color("182b40") if not selected else Color("283748")
	var edge := GOLD if selected else Color("38516a")
	if primary:
		base = Color("f2c47a")
		edge = Color("ffe6a7")
	for mode in ["normal","hover","pressed","disabled","focus"]:
		var bg := base
		var rim := edge
		var ink := NIGHT if primary else (GOLD if selected else IVORY)
		match mode:
			"hover":
				bg = base.lightened(0.09)
				rim = PAPER if primary else GOLD
			"pressed":
				bg = base.darkened(0.1)
				rim = GOLD
			"disabled":
				bg = Color("101e2f")
				rim = Color("283d52")
				ink = MUTED
			"focus":
				bg = Color.TRANSPARENT
				rim = Color("f7e8bf")
		var skin := frame(bg,rim,5)
		if mode == "focus":
			skin.set_border_width_all(2)
		elif primary:
			skin.border_width_bottom = 3
			skin.border_color = Color("c08d47") if mode=="normal" else rim
		item.add_theme_stylebox_override(mode,skin)
		item.add_theme_color_override("font_"+("" if mode=="normal" else mode+"_")+"color",ink)
	item.mouse_default_cursor_shape = CURSOR_ARROW if item.disabled else CURSOR_POINTING_HAND

func action(parent: Node, key: String, value: String, bounds: Rect2, callback: Callable, primary := false, selected := false) -> Button:
	var item := Button.new()
	item.name = key
	item.text = value
	item.add_theme_font_size_override("font_size",17 if primary else 15)
	dress(item,primary,selected)
	place(parent,item,bounds)
	item.pressed.connect(callback)
	return item

func icon_action(parent: Node, key: String, symbol: String, bounds: Rect2, callback: Callable, hint: String, extent := 19.0) -> Button:
	var item := action(parent,key,"",bounds,callback)
	item.tooltip_text = hint
	item.accessibility_name = hint
	emblem(item,symbol,bounds.size*0.5,extent,IVORY)
	return item

func picker(parent: Node, key: String, options: Array, current: String, bounds: Rect2, changed: Callable) -> OptionButton:
	var item := OptionButton.new()
	item.name = key
	item.fit_to_longest_item = false
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for choice in options:
		if choice in Run.CLASSES:
			item.add_icon_item(Icons.profession(choice),choice)
		else:
			item.add_item(choice)
	item.select(options.find(current))
	item.disabled = options.size()<2
	style_picker(item)
	place(parent,item,bounds)
	item.item_selected.connect(func(index: int): changed.call(options[index]))
	return item

func weapon_picker(parent: Control, build_data: Run.Party.Setup.Build, bounds: Rect2, changed: Callable) -> void:
	var weapons := build_data.weapon_options()
	var titles := weapons.map(func(data): return data.title)
	var field := picker(parent,"Weapon",titles,build_data.equipped.title,bounds,func(title): changed.call(String(weapons[titles.find(title)].id)))
	for i in weapons.size():
		field.set_item_icon(i,Icons.weapon(weapons[i]))
		field.get_popup().set_item_tooltip(i,weapons[i].attack_summary())
	field.select(titles.find(build_data.equipped.title))
	Inspect.bind(field,{"kind":"Weapon","title":build_data.equipped.title,"weapon_stats":UnitStats.weapon(build_data.equipped),"side":true})
	field.add_theme_font_size_override("font_size",14)
	field.add_theme_constant_override("arrow_margin",5)
	for state in ["normal","hover","pressed","disabled","focus"]:
		field.get_theme_stylebox(state).content_margin_left = 6

func passive_style(item: OptionButton, schools: Array) -> void:
	for i in schools.size():
		item.set_item_icon(i,Icons.profession(schools[i],true))
	item.select(item.selected)
	item.add_theme_constant_override("h_separation",12)
	for state in ["normal","hover","disabled","pressed"]:
		var box := item.get_theme_stylebox(state) as StyleBoxFlat
		box.bg_color = Color("483b36") if state=="hover" else Color("2b2630")
		box.border_color = BRASS if item.disabled else GOLD
		box.set_border_width_all(2)
		box.shadow_size = 4
		box.shadow_color = Color(GOLD,0.12)
		box.content_margin_left = 7
	item.add_theme_color_override("font_color",PAPER)

func build_icon(parent: Node, icon: Texture2D, bounds := Rect2()) -> void:
	var image := TextureRect.new()
	image.texture = icon
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	place(parent,image,bounds)

func base_stats(parent: Control, unit: CombatantDefinition, y: float) -> void:
	var stats := CombatantState.Stats.new(unit)
	var w := parent.size.x-2*PAD
	UnitStats.row(parent,UnitStats.vitals(stats),Rect2(PAD,y,w,25))
	UnitStats.row(parent,UnitStats.attacks(stats),Rect2(PAD,y+26,w,25))

func style_picker(item: OptionButton) -> void:
	dress(item)
	item.add_theme_font_size_override("font_size",16)
	item.add_theme_constant_override("arrow_margin",10)
	for mode in ["normal","hover","pressed","disabled","focus"]:
		item.get_theme_stylebox(mode).content_margin_left = 12
	var popup := item.get_popup()
	popup.add_theme_stylebox_override("panel",frame(FIELD,RIM,5))
	popup.add_theme_stylebox_override("hover",frame(Color("2a4058"),GOLD,3))
	popup.add_theme_constant_override("v_separation",9)
	popup.add_theme_constant_override("item_start_padding",10)
	popup.add_theme_color_override("font_color",IVORY)
	popup.add_theme_color_override("font_hover_color",GOLD)

func input(parent: Node, key: String, value: String, bounds: Rect2) -> LineEdit:
	var field := LineEdit.new()
	field.name = key
	field.text = value
	field.add_theme_font_size_override("font_size",16)
	field.add_theme_color_override("font_color",IVORY)
	for state in ["normal","focus"]:
		var box := frame(FIELD,GOLD if state=="focus" else RIM)
		box.content_margin_left = 12
		box.content_margin_right = 10
		field.add_theme_stylebox_override(state,box)
	place(parent,field,bounds)
	return field

func scroll_area(parent: Control, key: String, bounds: Rect2) -> ScrollContainer:
	var viewport := ScrollContainer.new()
	viewport.name = key
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	var bar := viewport.get_v_scroll_bar()
	bar.custom_minimum_size.x = 10
	bar.add_theme_stylebox_override("scroll",frame(FIELD,FIELD,3))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		var box := frame(Color("54718c") if state=="grabber" else GOLD,FIELD,4)
		box.content_margin_left = 4
		box.content_margin_right = 4
		bar.add_theme_stylebox_override(state,box)
	place(parent,viewport,bounds)
	return viewport

func column(viewport: ScrollContainer, spacing := 8) -> VBoxContainer:
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",spacing)
	viewport.add_child(body)
	return body

func text_line(parent: Node, value: String, color := IVORY, px := 15, fancy := false, bounds := Rect2()) -> Label:
	var line := Label.new()
	line.position = bounds.position
	line.size = bounds.size
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_color_override("font_color",color)
	line.add_theme_font_size_override("font_size",px)
	line.add_theme_constant_override("line_spacing",1)
	if fancy:
		line.add_theme_font_override("font",serif)
	parent.add_child(line)
	return line

func empty(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func hero_skills(template: CombatantDefinition) -> String:
	var titles := PackedStringArray()
	for rule in template.priorities:
		titles.append(rule.skill.title)
	return ", ".join(titles)

func legacy_list(parent: Control, bounds: Rect2) -> void:
	var list := column(scroll_area(parent,"LegacyList",bounds),7)
	if game.profile.is_empty():
		text_line(list,"Use skills and complete milestones to unlock new starting options.",SUBTLE,16)
	for id in game.profile:
		var entry: String = id
		match id:
			"Crown": entry = "Crown   ·   Hidden refuges in events"
			"Rescuer": entry = "Rescuer   ·   Companions at treasure caches"
			"Cross-training": entry = "Cross-training   ·   Secondary professions"
			_:
				if game.party.skills.has(id):
					entry = game.party.skills[id].skill.title
				else:
					entry += "   ·   Starting hero"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		list.add_child(row)
		if game.party.skills.has(id):
			var ability: SkillRule = game.party.skills[id]
			var holder := Control.new()
			holder.mouse_filter = MOUSE_FILTER_IGNORE
			holder.custom_minimum_size = Vector2(30,30)
			row.add_child(holder)
			skill_icon(holder,ability.skill,Vector2(15,15),28)
			var hint := Details.describe(ability.skill,null,ability,false)
			hint.extra = "Discovered in Expedition"
			Inspect.bind(row,hint)
		else:
			row.add_child(Emblem.new("Legacy",GOLD,28))
		text_line(row,entry,IVORY,15).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
