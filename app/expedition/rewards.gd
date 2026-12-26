extends "res://app/expedition/screen.gd"

const Offer = preload("res://app/expedition/offer.gd")
var choices: Array[Offer] = []
var buttons: Array[Button] = []
var preview: Control
var list: ScrollContainer
var permanent: bool

func build() -> void:
	permanent = game.phase=="legacy"
	backdrop()
	var site := game.world.sites[game.node]
	var region: String = World.BIOMES[site.region] if not permanent else "Central stronghold"
	header("The Heart falls" if permanent else game.world.title(game.node),site.kind,region.to_upper())
	var status := "Party level %d     ·     %d guardians     ·     %d / %d Threat" % [game.party.setup.level,game.guardians,game.threat,game.world.limit]
	ending(self,status,Rect2(right-660,19,490,42),SUBTLE,16)
	var width := minf(1240,span)
	var w := floorf((width-GAP)*0.52)
	var h := minf(height,790)
	var y := TOP+(height-h)/2
	var x := (size.x-width)/2
	var panel := plate(self,Rect2(x,y,w,h))
	preview = plate(self,Rect2(x+w+GAP,y,width-w-GAP,h),BRASS)
	var art := 207.0 if game.offers.size()<4 else 149.0
	_scenery(panel,art)
	var heading := "Choose one reward"
	if permanent:
		heading = "Choose a permanent unlock" if game.offers!=["Complete"] else "All starting options unlocked"
	elif site.kind=="Recruitment":
		heading = "Choose a companion"
	elif site.kind=="Event":
		heading = "Choose an action"
	section(panel,heading,art+8,"%d options" % game.offers.size() if game.offers.size()>1 else "")
	list = scroll_area(panel,"Choices",Rect2(PAD,art+54,w-PAD*2+10,h-art-76))
	var body := column(list,11)
	var narrative := game.message
	if site.kind=="Event":
		narrative = game.event_text(game.node)
	if narrative:
		text_line(body,narrative,MINT if game.message else SUBTLE,16)
	for i in game.offers.size():
		var offer := Offer.new(game,game.node,game.offers[i])
		choices.append(offer)
		_choice(body,offer,i,w-PAD*2)
	_select(clampi(flow.reward_index,0,choices.size()-1))
	list.set_deferred("scroll_vertical",flow.reward_scroll)
	list.get_v_scroll_bar().value_changed.connect(func(v): flow.reward_scroll = int(v))

func _scenery(panel: Control, h: float) -> void:
	var w := panel.size.x-2
	var art := landscape(panel,Rect2(1,1,w,h),maxf((h-10)/275,w*0.75/642),0.75,h-24)
	fade(art,Rect2(0,h-26,w,27),[Color(SURFACE,0),SURFACE])
	var active := game.party.active
	var setup := game.party.setup
	for i in active.size():
		var hero := active[i]
		var unit := setup.builds[hero].configure(setup.roster[hero])
		var x := w*0.405+(i-(active.size()-1)*0.5)*h*0.68
		portrait(art,unit,Vector2(x,h-25),(h-50)/177,true)

func _choice(parent: VBoxContainer, offer: Offer, i: int, width: float) -> void:
	var item := action(parent,"Choice%d" % i,"",Rect2(),_select.bind(i))
	var h := 104 if game.offers.size()<=3 else 82
	var cy := h*0.5
	item.custom_minimum_size.y = h
	item.accessibility_name = "%s, %s, %s" % [offer.category,offer.title,offer.subtitle]
	if offer.actor:
		portrait(item,offer.actor,Vector2(54,cy+32),0.42)
	elif offer.ability:
		skill_icon(item,offer.ability.skill,Vector2(54,cy),55)
	else:
		emblem(item,offer.symbol,Vector2(54,cy),42,offer.color)
	caption(item,offer.title,Rect2(106,cy-31,width-158,32),PAPER,20,true)
	var inset := 23 if offer.option=="Risk" else 0
	if inset:
		UnitStats.icon(item,"Health",Vector2(106,cy+7),20)
	caption(item,offer.subtitle,Rect2(106+inset,cy+3,width-158-inset,28),SUBTLE,15)
	var check := emblem(item,"Check",Vector2(width-24,cy),21,GOLD)
	check.name = "Chosen"
	buttons.append(item)

func _select(index: int) -> void:
	flow.reward_index = index
	for i in buttons.size():
		dress(buttons[i],false,i==index)
		buttons[i].get_node("Chosen").visible = i==index
	empty(preview)
	var offer := choices[index]
	var w := preview.size.x
	var h := preview.size.y
	var tint := offer.color.lerp(PAPER,0.24)
	fade(preview,Rect2(1,1,w-2,217),[Color(offer.color,0.15),Color(offer.color,0.0)])
	centered(preview,offer.category.to_upper(),Rect2(PAD,19,w-2*PAD,24),tint,14)
	if offer.actor:
		portrait(preview,offer.actor,Vector2(w/2,217),1.05)
	elif offer.ability:
		skill_icon(preview,offer.ability.skill,Vector2(w/2,136),118)
	else:
		emblem(preview,offer.symbol,Vector2(w/2,136),90,tint)
	centered(preview,offer.title,Rect2(PAD,229,w-2*PAD,47),PAPER,32,true)
	if offer.option=="Risk":
		UnitStats.row(preview,{"Health":offer.subtitle},Rect2(PAD,279,w-2*PAD,27),17)
	else:
		centered(preview,offer.subtitle,Rect2(PAD,279,w-2*PAD,27),tint,17)
	rule(preview,329)
	var details := column(scroll_area(preview,"Details",Rect2(PAD+10,350,w-2*PAD-10,h-449)),12)
	if offer.actor:
		_recruit(details,offer.actor)
	elif offer.ability:
		_skill(details,offer.info)
	else:
		text_line(details,offer.description,IVORY,18)
		if offer.option.begins_with("Train "):
			text_line(details,"Select the profession and weapon on the Party screen.",SUBTLE,16)
		if offer.option=="Risk" or offer.option=="Recover":
			_health(details,offer.option=="Risk")
	rule(preview,h-90)
	var verb := offer.verb
	if offer.ability or offer.actor:
		verb += " " + offer.title
	action(preview,"Claim",verb,Rect2(PAD,h-73,w-2*PAD,51),flow._claim.bind(offer.option,game.revision),true)

func _recruit(details: VBoxContainer, actor: CombatantDefinition) -> void:
	var passive := actor.primary.passive
	var unit := actor.duplicate() as CombatantDefinition
	if not permanent:
		unit.max_health += (game.party.setup.level-1)*Run.Party.Setup.TABLE.health_gain
	var gear := HBoxContainer.new()
	details.add_child(gear)
	build_icon(gear,Icons.profession(actor.primary.id))
	caption(gear,actor.primary.title,Rect2(),PAPER,16)
	build_icon(gear,Icons.weapon(actor.equipment))
	caption(gear,actor.equipment.title,Rect2(),SUBTLE,16)
	var stats := Control.new()
	stats.size = Vector2(details.get_parent().size.x-10,51)
	stats.custom_minimum_size.y = 51
	details.add_child(stats)
	base_stats(stats,unit,0)
	var skills := HBoxContainer.new()
	skills.add_theme_constant_override("separation",10)
	details.add_child(skills)
	for ability in actor.priorities:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(44,46)
		holder.focus_mode = FOCUS_ALL
		skills.add_child(holder)
		skill_icon(holder,ability.skill,Vector2(22,23),42)
		Inspect.bind(holder,Details.describe(ability.skill,unit,ability,false,actor.title))
	text_line(details,hero_skills(actor),SUBTLE,15)
	if permanent:
		text_line(details,"This hero becomes available during expedition setup.",MINT,15)
	else:
		text_line(details,"Passive   ·   "+passive.title,GOLD,16)
		text_line(details,passive.describe(),SUBTLE,15)

func _skill(details: VBoxContainer, info: Dictionary) -> void:
	Details.SkillStats.details(details,info.metrics)
	text_line(details,info.body,IVORY,17)
	if info.traits:
		text_line(details,info.traits,BLUE,15)
	text_line(details,info.extra,MINT,15)
	if info.glossary:
		text_line(details,info.glossary,SUBTLE,14)

func _health(details: VBoxContainer, risk: bool) -> void:
	var setup := game.party.setup
	for hero in game.party.active:
		var maximum := setup.builds[hero].stats_for(setup.roster[hero]).max_health
		var hp: int = game.party.vitals.get(hero,[maximum])[0]
		var next := maximum
		if risk:
			var levels_up := game.party.xp/100+1 < setup.TABLE.max_level
			var unsaved_hp := maximum+setup.TABLE.health_gain if levels_up else maximum
			next = maxi(1,ceili((hp if game.party.vitals.has(hero) else unsaved_hp)*0.6))
		var line := HBoxContainer.new()
		details.add_child(line)
		UnitStats.icon(line,"Health")
		text_line(line,"%s   ·   %d → %d HP" % [setup.hero_name(hero),hp,next],ROSE if risk else MINT,15)
