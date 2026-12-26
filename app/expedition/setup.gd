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
	_world(middle)
	_hero(hero)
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
	flow.starting_secondary = ""
	flow.extra = ""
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
	var roster := game.starting_party(starter,flow.starting_secondary)
	var keys := [""]
	keys.append_array(game.starting_skills(roster,starter))
	if flow.extra not in keys:
		flow.extra = ""
	game.apply_legacy(roster,starter,flow.extra)
	var unit := roster.setup.snapshot().party[0]
	var stats := CombatantState.Stats.new(unit)
	var h := panel.size.y
	var w := panel.size.x
	var scene_h := h-417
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
	var numbers := HBoxContainer.new()
	numbers.alignment = BoxContainer.ALIGNMENT_CENTER
	numbers.add_theme_constant_override("separation",10)
	place(panel,numbers,Rect2(PAD,y-14,w-PAD*2,28))
	numbers.add_child(Emblem.new("Heart",ROSE,16))
	caption(numbers,"%d HP" % stats.max_health,Rect2(),IVORY,15)
	numbers.add_child(Emblem.new("Energy",BLUE,17))
	caption(numbers,"%d EN" % stats.max_energy,Rect2(),IVORY,15)
	caption(numbers,"  ·  "+unit.equipment.title,Rect2(),SUBTLE,15)
	rule(panel,y+24)
	caption(panel,"Secondary profession",Rect2(PAD,y+38,w-2*PAD,22),SUBTLE,14)
	if schools:
		picker(panel,"Secondary",["None"]+schools,flow.starting_secondary if flow.starting_secondary else "None",Rect2(PAD,y+65,w-2*PAD,39),func(s):
			flow.starting_secondary = "" if s=="None" else s
			flow.extra = ""
			flow._render())
	else:
		_locked(panel,y+65,"Defeat a guardian to unlock")
	caption(panel,"Discovered skill",Rect2(PAD,y+116,w-2*PAD,22),SUBTLE,14)
	if keys.size()>1:
		var picks := ["Standard loadout"]
		for key in keys.slice(1):
			var spare := " (spare copy)" if key == Run.STARTER_HEALS.get(starter,"") else ""
			picks.append(roster.skills[key].skill.title + spare)
		picker(panel,"LegacySkill",picks,picks[keys.find(flow.extra)],Rect2(PAD,y+143,w-2*PAD,39),func(s):
			flow.extra = keys[picks.find(s)]
			flow._render())
	else:
		_locked(panel,y+143,"Discover a compatible skill in combat")
	rule(panel,y+201)
	caption(panel,"Starting skills",Rect2(PAD,y+213,w-2*PAD,24),GOLD,15)
	var index := 0
	for rule in unit.priorities:
		var holder := layer(panel,Rect2(PAD+index*49,y+247,41,41))
		holder.mouse_filter = MOUSE_FILTER_STOP
		skill_icon(holder,rule.skill,Vector2(20,20),40)
		var info := Details.describe(rule.skill,unit,rule,false,starter)
		info.side = true
		Inspect.bind(holder,info)
		index += 1
	paragraph(panel,hero_skills(unit),Rect2(PAD,y+296,w-2*PAD,42),SUBTLE,14)

func _locked(panel: Control, y: float, title: String) -> void:
	emblem(panel,"Lock",Vector2(PAD+10,y+18),18,MUTED)
	caption(panel,title,Rect2(PAD+30,y,panel.size.x-2*PAD-30,36),MUTED,14)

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
