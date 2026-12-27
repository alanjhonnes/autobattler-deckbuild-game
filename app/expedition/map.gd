extends "res://app/expedition/screen.gd"

const Atlas = preload("res://expedition/atlas.gd")
const Offer = preload("res://app/expedition/offer.gd")
const TIERS := ["Clear","Stirring","Spreading","Overwhelmed","Cataclysm"]
const TYPES := ["Battle","Elite","Boss","Camp","Recruitment","Event","Treasure"]

var atlas := Atlas.new()
var panel: Control
var selected: int
var routes: Array[int] = []
var stages: Array[EncounterDefinition] = []
var offers: Array = []
var expanded := -1
var report: ScrollContainer
var tabs: Array[Button] = []
var tab := 0

func build() -> void:
	header("World atlas")
	var world := game.world
	var width := clampf(span*0.32,418,470)
	var map_width := span-width-GAP
	var level := game.party.setup.level
	var company := action(self,"Party","Party   ·   Lv %d" % level,Rect2(right-318,19,164,42),flow._edit)
	company.tooltip_text = "Manage your heroes, equipment and skills"
	var config := "%s   ·   %d nodes" % [World.DIFFICULTY[world.difficulty],world.boss]
	caption(self,config,Rect2(margin+292,14,210,26),IVORY,15)
	caption(self,"Seed %d" % world.world_seed,Rect2(margin+292,38,210,26),SUBTLE,14)
	_threat(margin+499,right-margin-842)
	var frame_box := plate(self,Rect2(margin,TOP,map_width,height))
	atlas.name = "Atlas"
	atlas.game = game
	atlas.position = Vector2(1,1)
	atlas.size = Vector2(map_width-2,height-57)
	atlas.terrain.zoom = flow.map_zoom
	atlas.terrain.focus = flow.map_focus
	atlas.picked.connect(select)
	frame_box.add_child(atlas)
	_controls(frame_box)
	_legend(frame_box)
	panel = plate(self,Rect2(right-width,TOP,width,height))
	panel.name = "Location"
	for id in world.sites.size():
		if game.available(id):
			routes.append(id)
	select(flow.selected if flow.selected in routes else routes.front())
	var previous: Dictionary = flow.map_report
	if previous.get("node")==selected:
		expanded = previous.expanded
		_show(previous.tab)
		report.set_deferred("scroll_vertical",previous.scroll)

func _threat(x: float, w: float) -> void:
	var world := game.world
	var limit := world.limit
	var rank := world.tier(game.threat)
	var color := MINT if rank==0 else ROSE
	var bar := layer(self,Rect2(x,8,w,62))
	bar.mouse_filter = MOUSE_FILTER_STOP
	var details := PackedStringArray()
	for i in world.mods:
		details.append(World.MODS[i]+"  ·  "+World.DETAILS[i])
	details.append("At full Threat the only path leads to the Heart.")
	Inspect.bind(bar,{"title":"Threat","kind":TIERS[rank],"body":"\n".join(details)})
	emblem(bar,"Threat",Vector2(12,29),27,color)
	caption(bar,"Threat   %d / %d" % [game.threat,limit],Rect2(38,5,180,29),PAPER,16)
	ending(bar,TIERS[rank],Rect2(206,5,w-206,29),color,15)
	var step := (w-35)/limit
	for i in limit:
		var threshold := world.tier(i+1)>world.tier(i)
		var tint := color if i<game.threat else Color("935867") if threshold else Color("33445b")
		fill(bar,Rect2(38+step*i,37 if threshold else 39,step-3,13 if threshold else 9),tint)

func _controls(frame_box: Control) -> void:
	var keyboard := "Wheel to zoom   ·   Right-drag to pan   ·   Left or right to select"
	var center := icon_action(frame_box,"Recenter","Center",Rect2(15,15,38,38),atlas.center,"Recenter map\n"+keyboard,21)
	center.accessibility_name = "Recenter map"
	for i in 2:
		var factor := 1.25 if i==0 else 0.8
		var item := action(frame_box,"ZoomIn" if i==0 else "ZoomOut","+" if i==0 else "−",Rect2(15,59+39*i,38,36),atlas.zoom_by.bind(factor,atlas.size/2))
		item.add_theme_font_size_override("font_size",22)
		item.tooltip_text = "Zoom in" if i==0 else "Zoom out"
		item.accessibility_name = item.tooltip_text
	if game.message:
		var width := minf(frame_box.size.x-120,ThemeDB.fallback_font.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+36)
		var note := plate(frame_box,Rect2(15,atlas.size.y-45,width,31),RIM,Color("0e1c29ed"))
		note.mouse_filter = MOUSE_FILTER_IGNORE
		centered(note,game.message,Rect2(0,0,width,31),MINT,14)

func _legend(frame_box: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",8)
	place(frame_box,row,Rect2(10,height-55,frame_box.size.x-20,54))
	for i in TYPES.size():
		if i:
			var spacer := Control.new()
			spacer.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(spacer)
		var kind: String = TYPES[i]
		row.add_child(Emblem.new(kind,GOLD if kind=="Boss" else SUBTLE,20))
		caption(row,"Recruit" if kind=="Recruitment" else kind,Rect2(),IVORY,14)

func _step(amount: int) -> void:
	select(routes[posmod(routes.find(selected)+amount,routes.size())])
	panel.get_node("Next" if amount>0 else "Previous").grab_focus()

func select(id: int) -> void:
	if id not in routes:
		return
	selected = id
	flow.selected = id
	atlas.reveal(id)
	empty(panel)
	tabs.clear()
	stages.clear()
	var world := game.world
	var site := world.sites[id]
	var nameplate := world.title(id)
	var color: Color = Atlas.COLORS[site.region]
	var region: String = World.BIOMES[site.region]
	var w := panel.size.x
	if id == world.boss:
		region = "Central stronghold"
		color = ROSE
	if site.kind in ["Battle","Elite","Boss"]:
		stages = game.combat_route(id)
	offers = game.choices(id)
	expanded = 0 if stages.size()==3 else -1
	emblem(panel,site.kind,Vector2(PAD+20,48),40,color)
	caption(panel,region.to_upper(),Rect2(PAD+55,17,w-174,24),color,13)
	var font_size := 26 if nameplate.length()<16 else 22
	caption(panel,nameplate,Rect2(PAD+54,38,w-PAD*2-54,40),PAPER,font_size,true)
	if routes.size()>1:
		icon_action(panel,"Previous","Left",Rect2(w-99,18,34,34),_step.bind(-1),"Previous location",17)
		icon_action(panel,"Next","Right",Rect2(w-60,18,34,34),_step.bind(1),"Next location",17)
	var names := []
	if stages:
		names.append("Fights  %d" % stages.size())
	if offers:
		names.append("Rewards  %d" % offers.size() if stages else "Choices  %d" % offers.size())
	if names.is_empty():
		names.append("Details")
	names.append("Routes  %d" % routes.size())
	var item_width := (w-PAD*2+6)/names.size()
	for i in names.size():
		var button := action(panel,"Tab%d" % i,names[i],Rect2(PAD+i*item_width,91,item_width-6,37),_switch_report.bind(i))
		tabs.append(button)
	var warning := ""
	if game.threat==world.limit:
		warning = "Full Threat. Face the Heart now."
	elif id!=world.boss and world.tier(game.threat+1)>world.tier(game.threat):
		warning = "Last stop before the Heart" if game.threat+1==world.limit else "All enemies grow stronger after this stop"
	var footer := height-92
	if warning:
		footer -= 29
		centered(panel,warning,Rect2(PAD,footer+9,w-2*PAD,24),ROSE,14)
	rule(panel,footer)
	var enter: String = "Enter " + site.kind.to_lower()
	match site.kind:
		"Boss": enter = "Challenge guardian"
		"Elite": enter = "Challenge elite"
		"Recruitment": enter = "Meet recruits"
		"Treasure": enter = "Open treasure"
		"Event": enter = "Explore event"
	var label_text := "Face the Heart" if id==world.boss else enter+"    ·    +1 Threat"
	action(panel,"Enter",label_text,Rect2(PAD,height-73,w-2*PAD,51),flow._commit.bind(id,game.revision),true)
	report = scroll_area(panel,"Report",Rect2(PAD,144,w-2*PAD+8,footer-157))
	_show(0)

func _switch_report(index: int) -> void:
	if index != tab:
		_show(index)
		enter(report,"tab")

func _show(index: int) -> void:
	tab = index
	empty(report)
	report.scroll_vertical = 0
	for i in tabs.size():
		dress(tabs[i],false,i==tab)
	var body := column(report,9)
	if tab==tabs.size()-1:
		_routes(body)
	elif stages and tab==0:
		_fights(body)
	else:
		_rewards(body)

func _fights(body: VBoxContainer) -> void:
	var world := game.world
	var rank := world.tier(game.threat)
	if world.corrupted(selected,game.threat):
		text_line(body,"Corrupted   ·   +25% power, +15% attack speed",ROSE,14)
	if rank:
		var scaling := HBoxContainer.new()
		body.add_child(scaling)
		text_line(scaling,"Threat tier %d   ·   +%d%% power" % [rank,14*rank],ROSE,14)
		UnitStats.icon(scaling,"Health",Vector2.ZERO,18)
		text_line(scaling,"+%d%% HP scaling" % (9*rank),ROSE,14).autowrap_mode = TextServer.AUTOWRAP_OFF
	if world.difficulty:
		text_line(body,"%s   ·   +%d%% power" % [World.DIFFICULTY[world.difficulty],9*world.difficulty],SUBTLE,14)
	if world.sites[selected].kind=="Boss" and selected!=world.boss and 3 in world.mods:
		text_line(body,"Ancient Power   ·   +30% guardian power",ROSE,14)
	for i in stages.size():
		var encounter := stages[i]
		var last := i==stages.size()-1
		var item := action(body,"Fight%d" % i,"",Rect2(),_expand.bind(i),false,i==expanded)
		item.accessibility_name = "Fight %d, %s" % [i+1,encounter.title]
		item.custom_minimum_size.y = 58
		centered(item,str(i+1),Rect2(2,0,34,58),GOLD if last else SUBTLE,16)
		var hp := 0
		var actors := encounter.enemies.size()
		for j in actors:
			var enemy := encounter.enemies[j]
			hp += CombatantState.Stats.new(enemy).max_health
			portrait(item,enemy,Vector2(55+j*21,50),0.19 if enemy==encounter.enemies[0] and last and world.sites[selected].kind=="Boss" else 0.24)
		var x := 83.0+21*(actors-1)
		caption(item,encounter.title,Rect2(x,4,232,26),GOLD if last else PAPER,16)
		var description := "%d HP   ·   %s" % [hp,encounter.enemies[0].title if actors==1 else "%d enemies" % actors]
		UnitStats.icon(item,"Health",Vector2(x-2,31),18)
		caption(item,description,Rect2(x+18,29,204,23),SUBTLE,14)
		emblem(item,"Up" if i==expanded else "Down",Vector2(report.size.x-34,29),16,SUBTLE)
		if i==expanded:
			var detail := VBoxContainer.new()
			detail.name = "Scouting"
			body.add_child(detail)
			for enemy in encounter.enemies:
				var stats := CombatantState.Stats.new(enemy)
				if actors>1:
					var heading := HBoxContainer.new()
					detail.add_child(heading)
					UnitStats.icon(heading,"Health",Vector2.ZERO,18)
					text_line(heading,"%d HP   ·   %s" % [stats.max_health,enemy.title],IVORY,14)
				text_line(detail,Run.Encounters.scout_skills(enemy,stats),SUBTLE,14)
	if offers:
		var names := PackedStringArray()
		for option in offers:
			names.append(Offer.new(game,selected,option).title)
		var heading := "On victory   ·   +1 skill choice from corruption" if world.corrupted(selected,game.threat) else "On victory"
		text_line(body,heading,GOLD,15)
		text_line(body,"   ·   ".join(names),MINT,14)

func _expand(index: int) -> void:
	var scroll := report.scroll_vertical
	expanded = -1 if expanded==index else index
	_show(0)
	report.set_deferred("scroll_vertical",scroll)
	var item := report.find_child("Fight%d" % index,true,false) as Button
	_focus_fight.call_deferred(item)

func _focus_fight(item: Button) -> void:
	if not is_inside_tree() or not is_instance_valid(item) or not report.is_ancestor_of(item):
		return
	item.grab_focus()
	if expanded>=0:
		report.ensure_control_visible(report.find_child("Scouting",true,false))

func _rewards(body: VBoxContainer) -> void:
	var site := game.world.sites[selected]
	if site.kind=="Camp":
		text_line(body,"Rest and regroup",GOLD,22,true)
		text_line(body,"Restore the entire roster to full health and energy. Cooldowns clear and adrenaline resets.",IVORY,16)
		text_line(body,"Swap reserves into your active party as often as you like during this visit.",SUBTLE,16)
		return
	if site.kind=="Event":
		text_line(body,game.event_text(selected),SUBTLE,15)
	if selected==game.world.boss:
		text_line(body,"Choose one permanent unlock on victory.",GOLD,15)
	elif site.kind=="Recruitment":
		text_line(body,"Choose one companion. Their skills join the shared pool immediately.",SUBTLE,15)
	else:
		text_line(body,"Choose one reward",GOLD,15)
	for option in offers:
		var offer := Offer.new(game,selected,option)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		body.add_child(row)
		var holder := Control.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		holder.custom_minimum_size = Vector2(55,60)
		row.add_child(holder)
		if offer.actor:
			portrait(holder,offer.actor,Vector2(26,53),0.31)
		elif offer.ability:
			skill_icon(holder,offer.ability.skill,Vector2(26,29),42)
		else:
			emblem(holder,offer.symbol,Vector2(26,29),29,offer.color)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.mouse_filter = MOUSE_FILTER_IGNORE
		words.add_theme_constant_override("separation",2)
		row.add_child(words)
		text_line(words,offer.title,IVORY,17)
		text_line(words,offer.subtitle,offer.color.lerp(PAPER,0.27),14)
		if offer.ability:
			Details.SkillStats.summary(words,offer.info.metrics,Vector2.ZERO)
		if not offer.ability:
			text_line(words,offer.description,SUBTLE,14)
		if offer.info:
			row.focus_mode = FOCUS_ALL
			Inspect.bind(row,offer.info)

func _routes(body: VBoxContainer) -> void:
	for id in routes:
		var site := game.world.sites[id]
		var region: String = World.BIOMES[site.region] if id!=game.world.boss else "Central stronghold"
		var here := id==selected
		var item := action(body,"Route%d" % id,"",Rect2(),select.bind(id),false,here)
		item.mouse_entered.connect(_highlight.bind(id))
		item.mouse_exited.connect(atlas._clear_hover)
		item.focus_entered.connect(_highlight.bind(id))
		item.focus_exited.connect(atlas._clear_hover)
		item.accessibility_name = "%s, %s" % [game.world.title(id),region]
		item.custom_minimum_size.y = 59
		var danger := game.world.corrupted(id,game.threat)
		emblem(item,site.kind,Vector2(30,30),26,ROSE if danger else GOLD)
		caption(item,game.world.title(id),Rect2(57,4,240,26),IVORY,16)
		caption(item,region+("   ·   Corrupted" if danger else ""),Rect2(57,28,268,25),ROSE if danger else Atlas.COLORS[site.region],14)
		emblem(item,"Check" if here else "Right",Vector2(report.size.x-34,30),17,GOLD if here else SUBTLE)

func _highlight(id: int) -> void:
	atlas.hover = id
	atlas.queue_redraw()
