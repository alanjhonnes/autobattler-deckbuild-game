extends "res://app/expedition/screen.gd"

const SYMBOLS := ["Hourglass","Elite","Camp","Boss","Corruption"]
const EFFECTS := [
	"20% less time to explore",
	"More elite patrols on the atlas",
	"Fewer camps for recovery",
	"Guardians gain 30% power",
	"Corruption reaches encounters sooner",
]

var hero_options := []
var roster: Run.Party
var unit: CombatantDefinition
var bar: Array = []
var options: Array = []

func build() -> void:
	backdrop()
	header("New expedition","Compass","HOLLOW CROSSING")
	var panel_width := floorf((span-2*GAP)*0.325)
	var middle_width := span-2*(panel_width+GAP)
	var top := TOP + maxf(0,(height-820)*0.5)
	var h := minf(height,820)
	var middle := plate(self,Rect2(margin+panel_width+GAP,top,middle_width,h))
	var hero := plate(self,Rect2(margin,top,panel_width,h))
	var summary := plate(self,Rect2(right-panel_width,top,panel_width,h))
	_hero(hero)
	if flow.skill_slot>=0:
		_slots(middle)
		_library(summary)
	else:
		_world(middle)
		_summary(summary)

func _world(panel: Control) -> void:
	var w := panel.size.x-2*PAD
	section(panel,"World settings",17)
	caption(panel,"Map size",Rect2(PAD,61,w/2,24),SUBTLE,14)
	caption(panel,"Difficulty",Rect2(PAD+7+w/2,61,w/2,24),SUBTLE,14)
	var sizes := []
	for n in range(24,41):
		sizes.append("%d nodes" % n)
	picker(panel,"Size",sizes,"%d nodes" % flow.count,Rect2(PAD,89,w/2-7,41),func(s):
		flow.count = s.to_int()
		flow._render())
	picker(panel,"Difficulty",World.DIFFICULTY,World.DIFFICULTY[flow.difficulty],Rect2(PAD+7+w/2,89,w/2-7,41),func(s):
		flow.difficulty = World.DIFFICULTY.find(s)
		flow._render())
	caption(panel,"World seed",Rect2(PAD,141,w,24),SUBTLE,14)
	var seed_field := input(panel,"Seed",str(flow.config_seed),Rect2(PAD,169,w-56,41))
	seed_field.max_length = 9
	seed_field.select_all_on_focus = true
	seed_field.text_changed.connect(func(s: String):
		var digits := ""
		for c in s:
			if c >= "0" and c <= "9":
				digits += c
		if digits != s:
			var caret := seed_field.caret_column
			seed_field.text = digits
			seed_field.caret_column = maxi(0,caret-s.length()+digits.length())
		flow.config_seed = maxi(1,digits.to_int()))
	seed_field.focus_exited.connect(func(): seed_field.text = str(flow.config_seed))
	seed_field.text_submitted.connect(func(_s): seed_field.release_focus())
	icon_action(panel,"Randomize","Dice",Rect2(PAD+w-46,169,46,41),func():
		flow.config_seed = randi_range(1,999999999)
		seed_field.text = str(flow.config_seed),"Randomize seed",23)
	rule(panel,233)
	section(panel,"Challenges",250,"%d / %d" % [flow.flags.size(),World.MODS.size()])
	var spacing := floorf((panel.size.y-316)/5.0)
	for i in World.MODS.size():
		var enabled: bool = i in flow.flags
		var item := action(panel,"Challenge%d" % i,"",Rect2(PAD,297+i*spacing,w,spacing-8),flow._toggle.bind(i),false,enabled)
		item.accessibility_name = World.MODS[i] + (" selected" if enabled else "")
		item.accessibility_description = EFFECTS[i]
		var cy := item.size.y*0.5
		emblem(item,SYMBOLS[i],Vector2(29,cy),26,GOLD if enabled else SUBTLE)
		caption(item,World.MODS[i],Rect2(56,cy-24,w-103,25),GOLD if enabled else PAPER,16)
		caption(item,EFFECTS[i],Rect2(56,cy+1,w-95,22),SUBTLE,13)
		var check := plate(item,Rect2(w-38,cy-10,21,21),GOLD if enabled else Color("58738a"),GOLD if enabled else FIELD,4)
		check.mouse_filter = MOUSE_FILTER_IGNORE
		if enabled:
			emblem(item,"Check",check.get_rect().get_center(),16,NIGHT)

func _choose_hero(hero: String) -> void:
	flow.starter = hero
	flow.starting_passive = ""
	flow.starting_secondary = ""
	flow.starting_weapon = ""
	flow.starting_bar = []
	flow._render()

func _cycle(step: int) -> void:
	_choose_hero(hero_options[posmod(hero_options.find(flow.starter)+step,hero_options.size())])

func _hero(panel: Control) -> void:
	var starter: String = flow.starter
	for id in Run.CLASSES:
		if id in Run.STARTERS or id in game.profile:
			hero_options.append(id)
	var schools := game.starting_secondaries(starter)
	if flow.starting_secondary not in schools:
		flow.starting_secondary = ""
	roster = game.starting_party(starter,flow.starting_secondary,flow.starting_weapon,flow.starting_bar,flow.starting_passive)
	unit = roster.setup.snapshot().party[0]
	flow.starting_weapon = String(unit.equipment.id)
	for ability in unit.priorities:
		bar.append(String(ability.skill.id))
	flow.starting_bar = bar.duplicate()
	options = game.loadout_options(roster,starter)
	flow.skill_slot = mini(flow.skill_slot,mini(bar.size(),roster.setup.limit()-1))
	var h := panel.size.y
	var w := panel.size.x
	var scene_h := h-458
	var scene := landscape(panel,Rect2(1,1,w-2,scene_h),(scene_h-34)/276,0.765,scene_h-38)
	fade(scene,Rect2(0,0,w-2,70),[Color(NIGHT,0.95),Color(NIGHT,0)])
	fade(scene,Rect2(0,scene_h-46,w-2,46),[Color(SURFACE,0),SURFACE])
	centered(scene,"STARTING HERO",Rect2(0,14,w,26),GOLD,14)
	portrait(scene,unit,Vector2(w*0.5-8,scene_h-39),(scene_h-92)/165.0,true)
	icon_action(panel,"PreviousHero","Left",Rect2(PAD,scene_h/2-16,38,42),_cycle.bind(-1),"Previous hero")
	icon_action(panel,"NextHero","Right",Rect2(w-PAD-38,scene_h/2-16,38,42),_cycle.bind(1),"Next hero")
	var selector := picker(panel,"Starter",hero_options,starter,Rect2(PAD,scene_h,w-2*PAD,48),_choose_hero)
	selector.alignment = HORIZONTAL_ALIGNMENT_CENTER
	selector.add_theme_font_override("font",serif)
	selector.add_theme_font_size_override("font_size",24)
	var y := scene_h+76
	base_stats(panel,unit,y-17)
	y += 20
	rule(panel,y+24)
	var secondary_w := floorf((w-2*PAD)*0.39)
	var weapon_x := PAD+secondary_w+10
	caption(panel,"Secondary",Rect2(PAD,y+38,secondary_w,22),SUBTLE,14)
	picker(panel,"Secondary",["None"]+schools,flow.starting_secondary if flow.starting_secondary else "None",Rect2(PAD,y+65,secondary_w,39),func(s):
		flow.starting_secondary = "" if s=="None" else s
		flow._render())
	caption(panel,"Weapon",Rect2(weapon_x,y+38,w-weapon_x-PAD,22),SUBTLE,14)
	weapon_picker(panel,roster.setup.builds[starter],Rect2(weapon_x,y+65,w-weapon_x-PAD,39),func(id):
		flow.starting_weapon = id
		flow._render())
	caption(panel,"PASSIVE SKILL",Rect2(PAD,y+115,w-2*PAD,22),GOLD,13)
	var titles := {"None":""}
	var primary: ProfessionDefinition = Run.Party.CATALOG.playable()[starter].primary
	var hints := {}
	for id in game.starting_passives(starter):
		var passive: ProfessionDefinition.Passive = primary.passive if id == starter else primary.find_passive(id)
		hints[id] = passive.describe()
		titles[passive.title] = id
	var current := unit.passive.title if unit.passive else "None"
	var selector_passive := picker(panel,"StartingPassive",titles.keys(),current,Rect2(PAD,y+141,w-2*PAD,54),func(title):
		flow.starting_passive = titles[title]
		flow._render())
	passive_style(selector_passive,titles.values().map(func(key): return starter if key else ""))
	y += 12
	if selector_passive.disabled:
		selector_passive.text = "Defeat a guardian or the Heart"
	elif unit.passive:
		Inspect.hint(selector_passive,current,unit.passive.describe())
	for i in range(1,titles.size()):
		var school: String = titles[selector_passive.get_item_text(i)]
		selector_passive.get_popup().set_item_tooltip(i,starter+"   ·   "+hints[school])
	rule(panel,y+198)
	caption(panel,"Starting skills   %d / %d" % [bar.size(),roster.setup.limit()],Rect2(PAD,y+206,w-2*PAD,26),GOLD,15)
	if flow.skill_slot<0:
		action(panel,"EditSkills","Edit skills",Rect2(w-PAD-104,y+204,104,33),_slot.bind(mini(bar.size(),roster.setup.limit()-1)))
	var index := 0
	for rule in unit.priorities:
		var holder := layer(panel,Rect2(PAD+index*49,y+247,41,41))
		holder.mouse_filter = MOUSE_FILTER_STOP
		skill_icon(holder,rule.skill,Vector2(20,20),40)
		var info := Details.describe(rule.skill,unit,rule,false,starter)
		info.side = true
		Inspect.bind(holder,info)
		index += 1
	paragraph(panel,hero_skills(unit),Rect2(PAD,y+293,w-2*PAD,42),SUBTLE,14)

func _slot(index: int) -> void:
	flow.skill_slot = index
	flow._render()

func _choose(id: String) -> void:
	var index: int = flow.skill_slot
	var previous := bar.find(id)
	if previous>=0:
		bar.remove_at(previous)
	elif index<bar.size():
		bar.remove_at(index)
	bar.insert(mini(index,bar.size()),id)
	flow.starting_bar = bar
	_slot(mini(bar.size(),roster.setup.limit()-1))

func _remove(index: int) -> void:
	bar.remove_at(index)
	flow.starting_bar = bar
	_slot(index)

func _defaults() -> void:
	flow.starting_bar = []
	_slot(0)

func _slots(panel: Control) -> void:
	var w := panel.size.x-PAD*2
	var limit := roster.setup.limit()
	section(panel,"Skill priority",17,"%d / %d" % [bar.size(),limit])
	paragraph(panel,"Select a slot, then choose a skill. Heroes try skills in order from top to bottom.",Rect2(PAD,64,w,69))
	var passive := plate(panel,Rect2(PAD,112,w,62),GOLD,Color("2b2630"))
	build_icon(passive,Icons.profession(flow.starter if flow.starting_passive else "",true),Rect2(50,13,36,36))
	Details.SkillStats.icon(passive,"Passive",Vector2(8,18),26)
	caption(passive,"PASSIVE",Rect2(105,6,w-120,20),GOLD,12)
	caption(passive,unit.passive.title if unit.passive else "Empty",Rect2(105,26,w-120,28),PAPER,16)
	if unit.passive:
		Inspect.hint(passive,unit.passive.title,unit.passive.describe())
	for i in limit:
		var y := 187+i*74
		var filled := i<bar.size()
		var item := action(panel,"Slot%d" % i,"",Rect2(PAD,y,w-48 if filled else w,67),_slot.bind(i),false,i==flow.skill_slot)
		item.disabled = i>bar.size()
		centered(item,str(i+1),Rect2(0,0,40,67),GOLD if i==flow.skill_slot else SUBTLE,16)
		if filled:
			var skill := unit.priorities[i].skill
			skill_icon(item,skill,Vector2(68,33),43)
			caption(item,skill.title,Rect2(99,7,w-152,26),PAPER,16)
			var info := Details.describe(skill,unit,unit.priorities[i],false,unit.title)
			Details.SkillStats.summary(item,info.metrics,Vector2(99,35))
			Inspect.bind(item,info)
			item.accessibility_name = "Slot %d, %s" % [i+1,skill.title]
			var remove := icon_action(panel,"Remove%d" % i,"Close",Rect2(PAD+w-41,y+13,41,41),_remove.bind(i),"Remove skill")
			remove.disabled = bar.size()==1
		else:
			item.text = "Add skill" if i==bar.size() else "Empty"
	if options.size()<limit:
		paragraph(panel,"Discover more skills in combat to expand your starting options.",Rect2(PAD,548,w,47),SUBTLE,14)
	rule(panel,panel.size.y-98)
	action(panel,"Defaults","Restore defaults",Rect2(PAD,panel.size.y-74,w*0.49,50),_defaults)
	action(panel,"Done","Done",Rect2(PAD+w*0.52,panel.size.y-74,w*0.48,50),_slot.bind(-1),true)

func _library(panel: Control) -> void:
	var w := panel.size.x-PAD*2
	section(panel,"Available skills",17,"Slot %d" % (flow.skill_slot+1))
	paragraph(panel,"Starter skills and discoveries that match your professions and weapon. Choose an equipped skill to move it.",Rect2(PAD,62,w,79),SUBTLE,14)
	var list := column(scroll_area(panel,"Available",Rect2(PAD,148,w+10,panel.size.y-170)))
	for id in options:
		var ability: SkillRule = roster.skills[id]
		var skill := ability.skill
		var current := bar.find(id)
		var item := action(list,"Pick"+id,"",Rect2(),_choose.bind(id),false,current==flow.skill_slot)
		item.custom_minimum_size.y = 86
		item.accessibility_name = skill.title
		skill_icon(item,skill,Vector2(34,42),43)
		caption(item,skill.title,Rect2(70,7,w-74,26),PAPER,16)
		var note := "Discovered" if id in game.profile else "Starter skill"
		if current>=0:
			note = "Equipped   ·   Slot %d" % (current+1)
		caption(item,note,Rect2(70,55,w-74,24),MINT if current>=0 else SUBTLE,14)
		var info := Details.describe(skill,unit,ability,false)
		Details.SkillStats.summary(item,info.metrics,Vector2(70,32))
		info.extra = note
		info.side = true
		Inspect.bind(item,info)

func _summary(panel: Control) -> void:
	var w := panel.size.x
	var h := panel.size.y
	var limit := World.budget(flow.count,flow.difficulty,flow.flags)
	var count: int = 2 + flow.flags.size() - int(3 in flow.flags)
	section(panel,"Expedition rules",17)
	emblem(panel,"Threat",Vector2(PAD+16,91),32,ROSE)
	caption(panel,"Threat limit",Rect2(PAD+43,73,200,36),IVORY,19)
	var number := ending(panel,str(limit),Rect2(w-100,64,100-PAD,48),GOLD,32)
	number.add_theme_font_override("font",serif)
	var bar := (w-2*PAD+3)/limit
	for i in limit:
		var shade := Color("5a809a").lerp(Color("df8590"),float(i)/limit)
		fill(panel,Rect2(PAD+bar*i,121,bar-3,8),shade)
	paragraph(panel,"Each stop costs 1 Threat. Reach the Heart early or face it when the meter fills.",Rect2(PAD,145,w-2*PAD,78))
	rule(panel,223)
	section(panel,"Combat rewards",241)
	ending(panel,"Fights",Rect2(w-185,281,55,23),SUBTLE,13)
	ending(panel,"Skill choices",Rect2(w-123,281,100,23),SUBTLE,13)
	for i in 3:
		var y := 310 + i*39
		var kind: String = ["Battle","Elite","Boss"][i]
		emblem(panel,kind,Vector2(PAD+12,y+16),22,GOLD)
		caption(panel,["Battle","Elite","Guardian"][i],Rect2(PAD+36,y,122,32),IVORY,16)
		ending(panel,str(i+3),Rect2(w-180,y,41,32),IVORY,16)
		ending(panel,str(count+int(i>0)),Rect2(w-90,y,40,32),MINT,16)
	paragraph(panel,"Corruption adds one skill choice. Beat the Heart to choose from up to %d permanent unlocks." % count,Rect2(PAD,434,w-2*PAD,76))
	if 3 in flow.flags:
		paragraph(panel,"A guardian win adds one more choice to future rewards and victory unlocks.",Rect2(PAD,508,w-2*PAD,66),GOLD,14)
	paragraph(panel,"Defeat ends the run. You keep discoveries and completed milestones.",Rect2(PAD,h-131,w-2*PAD,52),SUBTLE,14)
	action(panel,"Begin","Begin expedition   →",Rect2(PAD,h-75,w-2*PAD,52),flow._begin,true)
	action(self,"Legacy","Your legacy    ·    %d" % game.profile.size(),Rect2(right-318,19,164,42),flow._legacy)
