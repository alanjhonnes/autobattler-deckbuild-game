extends "res://app/screen.gd"

const Campaign = preload("res://story/campaign.gd")
const Preview = preload("res://app/story/build_preview.gd")
const Chart = preload("res://app/story/scaling_chart.gd")
const Icons = preload("res://party/build_icons.gd")
const Icon = preload("res://party/skill_icon.gd")
const Value = SkillDefinition.Value
const Inspect = preload("res://app/inspect.gd")
const Details = preload("res://app/tooltip_content.gd")
const SkillStats = preload("res://party/skill_stats.gd")
const AUTO := "M4 9A8 8 0 0 1 20 10M20 4V10H14M20 15A8 8 0 0 1 4 14M4 20V14H10"
const MANUAL := "M8 14V5Q9 2 11 5V11V3Q13 0 14 3V11V5Q16 2 17 5V12V9Q19 6 20 9V17L16 22H10L3 13Q3 10 8 14Z"
const FILTER := "M2 6H7M11 6H22M2 12H14M18 12H22M2 18H6M10 18H22M7 4H11V8H7ZM14 10H18V14H14ZM6 16H10V20H6Z"
const POOL := -2
const PASSIVE := -1
const QUICK := ["All skills","Active skills","Passives","Primary","Secondary"]
const EFFECTS := ["Any","Damage","Healing","Protection","Stance","Status"]
var host
var game: Campaign
var id: String
var hero: Dictionary
var build: Campaign.Setup.Build
var stats: CombatantState.Stats
var page: Control
var quick := 0
var filters := {}
var picked := ""
var notice := ""
var equipped: ScrollContainer
var library: ScrollContainer
var chart: Chart
var modal: Control
var attributes := {}
var sidebar: Panel
var focused_attribute := ""
var refund_attribute := ""
var comparison_heading: Label
var tips := Inspect.new()
var rows := []
var cards := []
var inline_values := []
var previews := {}
var toast: Timer

func open(screen) -> void:
	host = screen
	game = host.game
	id = host.selected
	name = "BuildEditor"
	position = Vector2(36,176)
	size = Vector2(1208,600)
	toast = Timer.new()
	toast.one_shot = true
	add_child(toast)
	add_child(tips)
	toast.timeout.connect(func(): notice = ""; _message())
	_refresh(true)

func _panel(parent: Control, bounds: Rect2, fill := Color("102037fa"), rim := EDGE) -> Panel:
	var p := Panel.new()
	p.position = bounds.position
	p.size = bounds.size
	p.add_theme_stylebox_override("panel",frame(fill,rim,7))
	parent.add_child(p)
	return p

func _message() -> void:
	sidebar.get_node("Notice").text = notice

func _refresh(reset := false, keep_sidebar := false) -> void:
	if game.dirty:
		host._render()
		return
	var left := 0
	var right := 0
	if page:
		if not reset:
			left = equipped.scroll_vertical
			right = library.scroll_vertical
		if keep_sidebar:
			for child in page.get_children():
				if child != sidebar:
					page.remove_child(child)
					child.queue_free()
		else:
			remove_child(page)
			page.queue_free()
	if not keep_sidebar:
		page = Control.new()
		page.size = size
		add_child(page)
		attributes.clear()
		focused_attribute = ""
		refund_attribute = ""
	cards.clear()
	rows.clear()
	inline_values.clear()
	previews.clear()
	chart = null
	modal = null
	hero = game.data.heroes[id]
	build = game.build_for(id)
	stats = build.stats_for(game.templates[hero.job])
	host.canvas.get_node("Attributes").text = "Attributes   ·   %d pts" % build.remaining()
	var roster: Array = game.data.roster
	var w := mini(296,1208/roster.size()-5)
	for i in roster.size():
		var key: String = roster[i]
		var job: String = game.data.heroes[key].job
		var tab := button(page,"Hero"+key,"%s  ·  Lv %d  ·  %d pts" % [key,game.level(key),game.build_for(key).remaining()],Rect2(i*(w+6),0,w,42),_select.bind(key))
		tab.icon = Icons.profession(job)
		tab.accessibility_name = key+" · "+job+" · "+tab.text
		style(tab,false,key==id)
	if not keep_sidebar: _sidebar()
	_message()
	_update_ranks()
	_equipped()
	_compare(refund_attribute)
	_library()
	if focused_attribute: _focus_attribute(focused_attribute)
	equipped.set_deferred("scroll_vertical",left)
	library.set_deferred("scroll_vertical",right)

func _select(key: String) -> void:
	host.selected = key
	id = key
	picked = ""
	notice = ""
	filters.clear()
	quick = 0
	_refresh(true)

func _select_box(parent: Control, key: String, bounds: Rect2, items: Array, current: int, action: Callable) -> OptionButton:
	var box := OptionButton.new()
	box.name = key
	box.fit_to_longest_item = false
	box.position = bounds.position
	box.size = bounds.size
	box.add_theme_font_size_override("font_size",14)
	for item in items: box.add_item(item)
	box.select(current)
	if action.is_valid(): box.item_selected.connect(action)
	parent.add_child(box)
	return box

func _sidebar() -> void:
	var side := _panel(page,Rect2(0,52,278,548))
	sidebar = side
	caption(side,build.primary.title,Rect2(14,9,242,30),GOLD,21,true)
	caption(side,"Secondary profession",Rect2(14,44,248,21),MUTED,14)
	var jobs := ["None"]
	var keys := [""]
	for job in build.options:
		if job!=build.primary:
			jobs.append(job.title)
			keys.append(String(job.id))
	_select_box(side,"Secondary",Rect2(14,68,250,34),jobs,keys.find(hero.secondary),_change.bind("secondary",keys))
	caption(side,"Weapon",Rect2(14,111,248,21),MUTED,14)
	var weapons := []
	var titles := []
	for weapon in build.weapon_options():
		weapons.append(String(weapon.id))
		titles.append(weapon.title)
	_select_box(side,"Weapon",Rect2(14,135,250,34),titles,weapons.find(hero.weapon),_change.bind("weapon",weapons))
	caption(side,"Attributes",Rect2(14,187,138,28),IVORY,18,true)
	var points := caption(side,"",Rect2(151,187,112,28),GOLD,15)
	points.name = "Points"
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var y := 222
	for key in build.attributes():
		var row := _panel(side,Rect2(7,y,264,38),DEEP,DEEP)
		attributes[key] = row
		for step in [-1,1]:
			var up: bool = step==1
			var btn := button(row,("Raise" if up else "Refund")+key,"",Rect2(3+(42 if up else 0),3,40,32),_adjust.bind(key,step))
			btn.mouse_filter = MOUSE_FILTER_PASS
			btn.add_theme_font_size_override("font_size",13)
			if not up:
				btn.mouse_entered.connect(_compare.bind(key))
				btn.mouse_exited.connect(_compare.bind(""))
		var value := caption(row,"",Rect2(86,0,29,38),GOLD,15)
		value.name = "Rank"
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption(row,key,Rect2(116,0,148,38),IVORY,14)
		row.mouse_entered.connect(_focus_attribute.bind(key))
		row.mouse_exited.connect(_clear_focus)
		y += 42
	var msg := caption(side,"",Rect2(14,402,248,130),GOLD,14)
	msg.name = "Notice"
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.vertical_alignment = VERTICAL_ALIGNMENT_TOP

func _update_ranks() -> void:
	var remaining := build.remaining()
	sidebar.get_node("Points").text = "%d pts left" % remaining
	for key in attributes:
		var row: Panel = attributes[key]
		var rank := int(build.ranks.get(key,0))
		row.get_node("Rank").text = str(rank)
		for up in [false,true]:
			var btn: Button = row.get_node(("Raise" if up else "Refund")+key)
			var index := rank if up else rank-1
			var cost := int(build.TABLE.prices[index]) if index>=0 and index<build.MAX_RANK else 0
			btn.text = ("▲ " if up else "▼ ")+str(cost)
			btn.disabled = not cost or (up and remaining<cost)
			btn.accessibility_name = ("Raise " if up else "Lower ")+key+", "+str(cost)+" points"

func _adjust(key: String, step: int) -> void:
	if game.adjust_attribute(id,key,step):
		# Keep the controls under the pointer alive through repeated clicks.
		_refresh(false,true)

func _change(index: int, field: String, keys: Array) -> void:
	notice = game.change_equipment(id,field,keys[index])
	if notice: toast.start(6)
	picked = ""
	filters.erase("attribute")
	_refresh(true)

func _scroll(parent: Control, bounds: Rect2) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.position = bounds.position
	scroll.size = bounds.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",6)
	scroll.add_child(list)
	return scroll

func _icon(parent: Control, visual: SkillVisual, pos: Vector2, factor := .8) -> void:
	if not visual: return
	var icon := Icon.new()
	icon.visual = visual
	icon.position = pos
	icon.scale = Vector2.ONE*factor
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(icon)

func _tool(parent: Control, key: String, bounds: Rect2, path: String, hint: String, action: Callable, lit := false) -> Button:
	var btn := button(parent,key,"",bounds,action)
	btn.icon = Icons._icon(path,"ffcd79" if lit else "bde3f2",false)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.tooltip_text = hint
	btn.accessibility_name = hint
	style(btn,false,lit)
	return btn

func _equipped() -> void:
	var center := _panel(page,Rect2(288,52,556,548))
	var count := Campaign.ACTIVE_SLOTS
	caption(center,"Equipped   %d / %d" % [hero.bar.size(),count],Rect2(12,6,240,27),IVORY,18,true)
	comparison_heading = caption(center,"",Rect2(270,6,272,27),MINT,14)
	comparison_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for slot in range(PASSIVE,count):
		var key: String = hero.passive if slot==PASSIVE else hero.bar[slot] if slot<hero.bar.size() else ""
		var btn := button(center,"Slot"+str(slot),"" if key else "◇" if slot==PASSIVE else str(slot+1),Rect2(12+59*(slot+1),39,54,46),_click.bind(key,slot))
		style(btn,false,slot==PASSIVE or (key!="" and picked==key))
		_wire(btn,key,slot)
		if key:
			var entry = build.primary.find_passive(key) if slot==PASSIVE else game.rules[key].skill
			btn.accessibility_name = entry.title
			Inspect.bind(btn,_details(key))
			_icon(btn,entry.visual,Vector2(27,23),.9)
		elif slot==PASSIVE: btn.tooltip_text = "Passive"
	equipped = _scroll(center,Rect2(10,94,538,443))
	var list := equipped.get_child(0)
	if hero.passive: _passive_card(list,PASSIVE,build.primary.find_passive(hero.passive))
	for i in hero.bar.size(): _skill_card(list,hero.bar[i],i)

func _details(key: String) -> Dictionary:
	if build.primary.find_passive(key):
		var passive := build.primary.find_passive(key)
		return {"title":passive.title,"kind":build.primary.title+" · Passive","body":passive.describe(),"icon":passive.visual}
	var unit := build.configure(game.templates[hero.job])
	var hero_title: String = hero.job if id==Campaign.HERO else id
	return Details.describe(_preview(key).skill,unit,game.rules[key],key in hero.manual,hero_title,stats)

func _compare(refund: String) -> void:
	refund_attribute = refund
	var lowering := not refund.is_empty()
	comparison_heading.text = "Current → Previous rank" if lowering else "Current → Next rank"
	comparison_heading.add_theme_color_override("font_color",ROSE if lowering else MINT)
	for item in rows:
		var attr: String = item[1]
		var label: Label = item[2]
		var info: Preview = item[3]
		if not attributes.has(attr):
			label.text = "Not trained"
			continue
		var step := 1
		if lowering: step = -1 if attr==refund else 0
		var result := info.comparison(item[4],attr,step)
		label.text = result.text
		label.add_theme_color_override("font_color",ROSE if result.change<0 else MINT if result.change>0 else MUTED)

func _passive_card(list: Node, slot: int, passive: ProfessionDefinition.Passive) -> void:
	var key := String(passive.id)
	var card := _card(list,key,slot,true)
	_icon(card,passive.visual,Vector2(25,25))
	caption(card,"PASSIVE",Rect2(50,4,180,17),GOLD,12)
	caption(card,passive.title,Rect2(50,20,245,24),IVORY,16,true)
	_wrap(card,passive.describe(),slot,48)

func _card(list: Node, key: String, slot: int, passive := false) -> Button:
	var card := button(list,("Available" if slot==POOL else "Equipped")+key,"",Rect2(),_click.bind(key,slot))
	style(card,false,passive or key==picked)
	if passive: Inspect.bind(card,_details(key))
	_wire(card,key,slot)
	return card

func _wrap(card: Button, text: String, slot: int, y: int) -> void:
	var width := 292 if slot==POOL else 490
	var line := caption(card,text,Rect2(10,y,width,20),IVORY,14)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.custom_minimum_size.y = y+line.get_minimum_size().y+12

func _preview(key: String) -> Preview:
	if not previews.has(key):
		previews[key] = Preview.new(game.rules[key].skill,build,stats)
	return previews[key]

func _skill_card(list: Node, key: String, slot: int) -> void:
	var card := _card(list,key,slot)
	var info := _preview(key)
	var pool := slot==POOL
	var width := 292 if pool else 490
	_icon(card,info.skill.visual,Vector2(25,24))
	var title := caption(card,info.skill.title,Rect2(50,6,width-43,30),IVORY,17,true)
	if not pool:
		# Keep the skill inspector off the effect rows, which have their own chart.
		title.mouse_filter = MOUSE_FILTER_PASS
		Inspect.bind(title,_details(key))
		var manual: bool = key in hero.manual
		_tool(card,"Mode"+key,Rect2(465,6,38,33),MANUAL if manual else AUTO,"Manual · Switch to Auto" if manual else "Auto · Switch to Manual",_toggle.bind(key),manual)
		caption(card,str(slot+1),Rect2(430,7,30,31),GOLD,15)
	_metrics(card,info,pool)
	var y := _rich(card,info,info.description,68,width,pool,14,IVORY)
	if not pool:
		var keys := []
		for index in info.values.size():
			var binding := info.values[index]
			if not binding.rule: continue
			for attr in binding.rule.weights:
				keys.append(attr)
				var row := _panel(card,Rect2(10,y+4,width,29),DEEP,DEEP)
				row.mouse_filter = MOUSE_FILTER_PASS
				var effect_title := "%s   ·   %s" % [info.label(index),attr]
				caption(row,effect_title,Rect2(6,0,273,29),IVORY,13)
				var comparison := caption(row,"",Rect2(279,0,205,29),MUTED,13)
				comparison.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rows.append([row,attr,comparison,info,index])
				row.mouse_entered.connect(_inspect.bind(info,index,[attr]))
				row.mouse_exited.connect(_clear_focus)
				y += 33
		cards.append([card,keys])
	card.custom_minimum_size.y = y+12

func _metrics(card: Button, info: Preview, pool: bool) -> void:
	var x := 10
	var kind := SkillStats.kind(info.skill)
	for key in [kind]+info.metrics.keys():
		var icon := SkillStats.icon(card,key,Vector2(x,42),20)
		icon.mouse_filter = MOUSE_FILTER_PASS
		icon.tooltip_text = key
		x += 22
		if key==kind:
			x += 6
			continue
		var width := 29 if key in ["Energy","Adrenaline","Free"] else 53
		_rich(card,info,info.metrics[key],43,width,pool,13,IVORY,x)
		x += width

func _rich(parent: Button, info: Preview, content: String, y: int, width: int, pool: bool, px: int, color: Color, x := 10) -> int:
	var line := RichTextLabel.new()
	line.position = Vector2(x,y)
	line.size = Vector2(width,1)
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.meta_underlined = false
	line.mouse_filter = MOUSE_FILTER_IGNORE if pool else MOUSE_FILTER_PASS
	line.add_theme_font_size_override("normal_font_size",px)
	line.add_theme_color_override("default_color",color)
	parent.add_child(line)
	line.text = content
	if not pool:
		inline_values.append([line,info,content])
		line.meta_hover_started.connect(_inspect_inline.bind(info))
		line.meta_hover_ended.connect(func(_meta): _clear_focus())
	return y+ceili(line.get_content_height())

func _toggle(key: String) -> void:
	game.toggle(id,key,true)
	_refresh()

func _focus_attribute(key: String) -> void:
	focused_attribute = key
	for item in cards:
		item[0].modulate.a = 1. if key in item[1] else .46
	for item in rows:
		item[0].modulate.a = 1. if key==item[1] else .45
		item[0].add_theme_stylebox_override("panel",frame(Color("204b4c") if key==item[1] else DEEP,DEEP))
	for item in inline_values:
		var text: String = item[2]
		var info: Preview = item[1]
		for i in info.values.size():
			var rule := info.values[i].rule
			if rule:
				var color := "fff19f" if rule.weights.has(key) else "657382"
				text = text.replace("[url=%d][color=#73ddc6]" % i,"[url=%d][color=#%s]" % [i,color])
		item[0].text = text

func _clear_focus() -> void:
	focused_attribute = ""
	if is_instance_valid(chart):
		chart.hide()
		chart.queue_free()
		chart = null
	for row in attributes.values():
		row.modulate.a = 1.
		row.add_theme_stylebox_override("panel",frame(DEEP,DEEP))
	for item in cards: item[0].modulate.a = 1.
	for item in rows:
		item[0].modulate.a = 1.
		item[0].add_theme_stylebox_override("panel",frame(DEEP,DEEP))
	for item in inline_values:
		if item[0].text != item[2]: item[0].text = item[2]

func _inspect_inline(meta: Variant, info: Preview) -> void:
	var index := int(meta)
	_inspect(info,index,info.values[index].rule.weights.keys())

func _inspect(info: Preview, index: int, keys: Array) -> void:
	_clear_focus()
	if not keys or get_viewport().gui_is_dragging(): return
	for attr in attributes:
		var row: Control = attributes[attr]
		row.modulate.a = 1. if attr in keys else .4
		if attr in keys: row.add_theme_stylebox_override("panel",frame(Color("204b4c"),MINT))
	var curves := {}
	for key in keys: curves[key] = info.series(index,key)
	chart = Chart.new()
	chart.configure(info.skill.title+" · "+info.label(index),curves,info.ranks)
	chart.z_index = 20
	page.add_child(chart)
	var y := page.get_local_mouse_position().y
	chart.position = Vector2(857,clampf(y-chart.size.y/2,0,size.y-chart.size.y))

func _library() -> void:
	var side := _panel(page,Rect2(854,52,354,548))
	caption(side,"Skill library",Rect2(12,6,210,27),IVORY,18,true)
	_select_box(side,"QuickFilter",Rect2(12,38,280,36),QUICK,quick,_filter)
	_tool(side,"Advanced",Rect2(300,38,42,36),FILTER,"Advanced filters",_advanced,not filters.is_empty())
	library = _scroll(side,Rect2(10,84,336,412))
	var list := library.get_child(0)
	var total := 0
	if quick in [0,2,3]:
		for passive in build.primary.passives():
			if passive.id != hero.passive and _matches_passive(passive):
				_passive_card(list,POOL,passive)
				total += 1
	if quick!=2:
		for key in game.data.learned:
			if key in hero.bar or not game.eligible(build,key): continue
			var info := _preview(key)
			if not _matches(info): continue
			_skill_card(list,key,POOL)
			total += 1
	caption(side,"%d shown" % total,Rect2(240,6,100,27),MUTED,13).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not total:
		caption(side,"No matching learned skills",Rect2(18,123,300,30),MUTED,15)
	var back := button(side,"ReturnSkill","Return to library",Rect2(12,503,330,35),_click.bind("",POOL))
	_wire(back,"",POOL)

func _filter(index: int) -> void:
	quick = index
	picked = ""
	_refresh()

func _matches_passive(passive: ProfessionDefinition.Passive) -> bool:
	return filters.is_empty() or (filters.size()==1 and filters.has("name") and passive.title.containsn(filters.name))

func _matches(info: Preview) -> bool:
	var skill := info.skill
	if quick==3 and skill.profession!=build.primary: return false
	if quick==4 and (not build.secondary or skill.profession!=build.secondary): return false
	if filters.has("name") and not skill.title.containsn(filters.name): return false
	if skill.energy_cost>filters.get("energy",INF) or skill.cooldown>filters.get("cooldown",INF): return false
	if filters.has("attribute"):
		var found := false
		for binding in info.values:
			if binding.rule and binding.rule.weights.has(filters.attribute): found = true
		if not found: return false
	match filters.get("effect",""):
		"Damage": return GameplayTag.DAMAGE in skill.gameplay_tags()
		"Healing": return GameplayTag.HEALING in skill.gameplay_tags()
		"Protection":
			for value in info.values:
				if value.role==Value.Role.REDUCTION: return true
			return false
		"Stance": return preload("res://party/skill_stats.gd").kind(skill)=="Stance"
		"Status": return not skill.links().is_empty()
	return true

func _advanced() -> void:
	_clear_focus()
	modal = _panel(page,Rect2(-36,-176,1280,800),Color("040915dc"))
	modal.z_index = 30
	var dialog := _panel(modal,Rect2(414,204,452,374),PANEL,GOLD)
	caption(dialog,"Advanced filters",Rect2(22,14,340,32),GOLD,22,true)
	_tool(dialog,"Close",Rect2(392,15,38,34),"M5 5L19 19M19 5L5 19","Close",_close)
	var search := LineEdit.new()
	search.placeholder_text = "Skill name"
	search.text = filters.get("name","")
	search.position = Vector2(22,65)
	search.size = Vector2(408,38)
	dialog.add_child(search)
	var options := {"attribute":["Any"]+Array(build.attributes()),"effect":EFFECTS,"energy":["Any",0,5,8,10,12,15],"cooldown":["Any",3,5,8,10,15,20]}
	var fields := {}
	var titles := ["Scales with","Effect","Max energy","Max cooldown (s)"]
	for i in options.size():
		var key: String = options.keys()[i]
		var x := 22+i%2*210
		var y := 120+floori(i/2.)*83
		caption(dialog,titles[i],Rect2(x,y,186,25),MUTED,15)
		var items: Array = options[key]
		var selected := maxi(0,items.find(filters.get(key,"Any")))
		fields[key] = _select_box(dialog,key,Rect2(x,y+27,198,36),items.map(func(item): return str(item)),selected,Callable())
	var apply := func():
		filters.clear()
		if search.text.strip_edges(): filters.name = search.text.strip_edges()
		for key in fields:
			if fields[key].selected: filters[key] = options[key][fields[key].selected]
		picked = ""
		_refresh()
	search.text_submitted.connect(func(_text): apply.call())
	_tool(dialog,"Clear",Rect2(22,308,52,42),"M4 4V10H10M4 10A9 9 0 1 1 6 19","Clear filters",func():
		search.clear()
		for field in fields.values(): field.select(0)
	)
	_tool(dialog,"Apply",Rect2(378,308,52,42),"M3 12L9 18L21 5","Apply filters",apply,true)
	search.grab_focus()

func _close() -> void:
	modal.queue_free()
	modal = null

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and (modal or picked):
		if modal: _close()
		else: _pick("")
		get_viewport().set_input_as_handled()

func _wire(btn: Button, key: String, slot: int) -> void:
	btn.set_drag_forwarding(_drag.bind(btn,key),_can_drop.bind(slot),_drop.bind(slot))
	if key and picked==key: btn.add_theme_stylebox_override("normal",frame(Color("234953"),MINT))

func _drag(_pos: Vector2, btn: Button, key: String) -> Variant:
	if not key: return null
	_clear_focus()
	var ghost := PanelContainer.new()
	ghost.add_theme_stylebox_override("panel",frame(DEEP,GOLD))
	var title := Label.new()
	title.text = "  %s  " % (build.primary.find_passive(key).title if build.primary.find_passive(key) else game.rules[key].skill.title)
	ghost.add_child(title)
	btn.set_drag_preview(ghost)
	return key

func _can_drop(_pos: Vector2, data: Variant, slot: int) -> bool:
	if not data is String or not data: return false
	if build.primary.find_passive(data):
		return slot==PASSIVE or (slot==POOL and hero.passive==data)
	if slot==POOL: return data in hero.bar
	return slot>=0 and data in game.data.learned and game.eligible(build,data)

func _drop(_pos: Vector2, data: Variant, slot: int) -> void:
	_move.call_deferred(data,slot)

func _move(key: String, slot: int) -> void:
	if not _can_drop(Vector2.ZERO,key,slot): return
	if build.primary.find_passive(key):
		game.change_equipment(id,"passive","" if slot==POOL else key)
	elif slot==POOL:
		game.toggle(id,key)
	else:
		game.place_skill(id,key,slot)
	_pick("")

func _pick(key: String) -> void:
	picked = key
	_refresh()

func _click(key: String, slot: int) -> void:
	if picked and picked!=key and _can_drop(Vector2.ZERO,picked,slot):
		_move(picked,slot)
	else:
		_pick("" if key==picked else key)
