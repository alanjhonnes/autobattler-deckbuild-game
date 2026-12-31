extends "res://app/screen.gd"

@onready var feedback := get_node("/root/Feedback")

signal menu
signal launch
const Campaign = preload("res://story/campaign.gd")
const Region = Campaign.Region
const Progression = Campaign.Progression
const Actor = preload("res://combat/view/pixel_actor.gd")
const Landscape = preload("res://combat/view/crossing.gd")
const Emblem = preload("res://expedition/emblem.gd")
const Icon = preload("res://party/skill_icon.gd")
const Details = preload("res://app/tooltip_content.gd")
const Rows = preload("res://party/attribute_rows.gd")
const PAPER := Color("fff2d9")

var game: Campaign
var invalid := false
var canvas: Control
var tab := "Village"
var selected := "Hero"
var party_tab := "Build"
var site := ""
var mission := "main"
var team := []
var actors := []
var elapsed := 0.0

func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()
	_render()

func _fit() -> void:
	fit_screen(800,1280)
	if canvas:
		canvas.position = (size-Vector2(1280,800))*0.5

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("080f1d"))

func _process(delta: float) -> void:
	elapsed += delta
	for actor in actors:
		actor.clock = elapsed
		actor.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if tab != "Village":
			_go("Village")
		else:
			menu.emit()

func _panel(rect: Rect2, color := Color("102037f5")) -> void:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.add_theme_stylebox_override("panel",frame(color,EDGE,10))
	canvas.add_child(panel)

func _text(value: String, x: float, y: float, w: float, px := 16, color := IVORY, fancy := false) -> Label:
	return caption(canvas,value,Rect2(x,y,w,px+14),color,px,fancy)

func _mark(symbol: String, x: float, y: float, ink := GOLD, extent := 32) -> void:
	var emblem := Emblem.new(symbol,ink,extent)
	emblem.size = Vector2.ONE*extent
	emblem.position = Vector2(x,y)-emblem.size/2
	canvas.add_child(emblem)

func _portrait(job: String, x: float, y: float, factor: float) -> void:
	var unit: CombatantDefinition = game.templates[job]
	var actor := Actor.new()
	actor.profile = unit.appearance
	actor.weapon = unit.equipment
	actor.position = Vector2(x,y)
	actor.scale = Vector2.ONE*factor
	actors.append(actor)
	canvas.add_child(actor)

func _go(where: String) -> void:
	if where == tab:
		return
	tab = where
	if tab == "Party":
		party_tab = "Build"
	_switch_tab()

func _switch_tab() -> void:
	retire(canvas)
	canvas = null
	_render()
	move_child(canvas,0)
	enter(canvas,"tab")

func _render() -> void:
	actors.clear()
	if canvas:
		remove_child(canvas)
		canvas.queue_free()
	canvas = Control.new()
	canvas.size = Vector2(1280,800)
	add_child(canvas)
	_fit()
	var background := Landscape.new()
	background.position = Vector2(-440,-120)
	background.scale = Vector2.ONE*2.35
	background.modulate = Color("9599ad")
	canvas.add_child(background)
	_panel(Rect2(0,0,1280,86),Color("091426fa"))
	_mark("Compass",58,43,GOLD,46)
	_text("S T O R Y     /     0 1",100,9,340,12,GOLD)
	_text("Greenvale",98,27,300,30,PAPER,true)
	button(canvas,"Menu","Main menu",Rect2(1096,21,146,44),menu.emit)
	if invalid:
		_text("Story save and backup could not be read. Both files have been preserved.",60,160,1170,22)
		return
	if game.dirty:
		_text("Could not save your progress.",60,160,750,22)
		button(canvas,"Retry","Retry save",Rect2(60,230,260,48),_retry,true)
		return
	if game.data.is_empty():
		_start()
		return
	var d := game.data
	_mark("Treasure",967,42)
	_text("%d gold" % d.gold,992,26,104,17,GOLD)
	var x := 280
	for section in ["Village","World map","Party","Trainer","Cheats"]:
		button(canvas,section.replace(" ",""),section,Rect2(x,21,122,44),_go.bind(section),tab==section)
		x += 130
	match tab:
		"Village": _village()
		"World map": _map()
		"Party","Trainer": _skills()
		"Deploy": _deploy()
		"Cheats": _cheats()
	if tab == "Party" and party_tab == "Build":
		return
	_panel(Rect2(36,714,1208,62))
	_mark("Event",70,745,MINT,24)
	_text(d.message,99,729,1125,16,MINT)

func _cheats() -> void:
	_panel(Rect2(240,120,800,550))
	_text("Story cheats",280,146,700,30,PAPER,true)
	_text("Changes are saved immediately to this campaign.",280,200,720,17,GOLD)
	var count: int = game.data.roster.size() - 1
	var full := count == Region.COMPANIONS.size()
	_text("%d of %d companions recruited" % [count,Region.COMPANIONS.size()],280,268,430,20)
	var recruit_title := "All heroes recruited" if full else "Recruit all heroes"
	var recruit := button(canvas,"RecruitAll",recruit_title,Rect2(750,260,250,50),_apply_cheat.bind(game.recruit_all),not full)
	recruit.disabled = full
	var learned: int = game.data.learned.size()
	_text("%d of %d skills learned" % [learned,game.rules.size()],280,347,430,20)
	_text("Class and equipment requirements still apply.",280,384,450,16,MUTED)
	var complete := learned == game.rules.size()
	var title := "All skills unlocked" if complete else "Unlock all skills"
	var unlock := button(canvas,"UnlockAllSkills",title,Rect2(750,354,250,50),_apply_cheat.bind(game.unlock_all_skills),not complete)
	unlock.disabled = complete
	_text("Balance    ·    %d gold" % game.data.gold,280,467,430,20)
	button(canvas,"GainGold","Gain %d gold" % Campaign.CHEAT_GOLD,Rect2(750,460,250,50),_apply_cheat.bind(game.gain_gold),true)
	var levels := PackedStringArray()
	var capped := true
	for id in game.data.roster:
		var current := game.level(id)
		levels.append("%s Lv %d" % [id,current])
		if current < Progression.TABLE.max_level:
			capped = false
	_text("Party levels",280,546,430,20)
	_text("   ·   ".join(levels),280,583,455,16,MUTED)
	var level_title := "All heroes at max level" if capped else "Level up all heroes"
	var level_button := button(canvas,"LevelUpAll",level_title,Rect2(750,555,250,50),_apply_cheat.bind(game.level_up_all),not capped)
	level_button.disabled = capped

func _apply_cheat(action: Callable) -> void:
	action.call()
	_render()

func _retry() -> void:
	if game.save():
		launch.emit()

func _start() -> void:
	_text("Choose your first hero",58,115,1150,42,PAPER,true)
	_text("One traveller. A village cut off from the world. A road to reopen.",60,178,1130,18)
	for i in Region.STARTERS.size():
		var job: String = Region.STARTERS[i]
		var x := 41+i*202
		_panel(Rect2(x,260,188,377),Color("102037df"))
		_portrait(job,x+88,433,1.04)
		_text(job,x+14,458,160,23,PAPER,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text("%d HP" % game.templates[job].max_health,x+14,503,160,15,MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pick := button(canvas,job,"Choose",Rect2(x+16,558,156,48),_choose.bind(job),true)
		var titles := []
		for rule in game.templates[job].priorities:
			titles.append(rule.skill.title)
		pick.tooltip_text = "Starting skills   ·   " + ", ".join(titles)

func _choose(job: String) -> void:
	game.start(job)
	_render()

func _village() -> void:
	var d := game.data
	_panel(Rect2(36,120,521,565))
	_text("T H E   R O A D   W A R D E N",68,152,461,13,GOLD)
	var title := "Clear the road"
	var summary := "Raiders have cut the eastern road. Drive them from the grasslands so our healer can reach the village."
	var action := "Accept quest"
	var callback := _quest
	if "accepted" in d.quests:
		action = "Open world map"
		callback = _go.bind("World map")
		summary = "Defeat the guard in Windward Grasslands to secure your reward. The patrol and den follow automatically."
	if "road" in d.cleared:
		title = "Safe passage"
		summary = "The road is open. Mira offers her healing skills to your company. The warden has 15 gold for you."
		action = "Claim reward and recruit Mira"
		if "Mira" in d.heroes:
			summary = "The road is open. The warden has 15 gold for you."
			action = "Claim reward"
		callback = _quest
	if "returned" in d.quests:
		title = "Alderwood patrol"
		summary = "Train a new skill, equip it in Party, then take Mira into Alderwood to find a missing scout."
		action = "Open world map"
		callback = _go.bind("World map")
	if "wood" in d.cleared and "Rowan" not in d.heroes:
		title = "A scout returns"
		summary = "Rowan has followed the raiders to the Ember Mines. Invite the ranger to join your party."
		action = "Recruit Rowan"
		callback = _quest
	if "wood" in d.cleared and "Rowan" in d.heroes:
		title = "Into the mines"
		summary = "Rescue Garrick in the first five fights of the Ember Mines. Your party will recover before the lower shaft."
		if "Garrick" in d.heroes:
			summary = "Clear the Ember Mines. Your party will recover before the lower shaft."
		action = "Open world map"
		callback = _go.bind("World map")
	if "mine" in d.cleared:
		title = "The Hollow Warden"
		summary = "Garrick has revealed the way to Hollow Keep. Gather your companions and defeat its warden."
	if "keep" in d.cleared:
		title = "Greenvale secured"
		summary = "The warden has fallen. The trainer can now teach Nightfall, the Warden’s signature attack."
	_text(title,68,195,456,34,PAPER,true)
	var body := _text("",68,270,430,20)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size = Vector2(430,140)
	body.text = summary
	button(canvas,"Quest",action,Rect2(68,460,454,56),callback,true)
	_mark("Camp",92,600,MINT,38)
	_text("Rested at Greenvale",130,563,380,21,IVORY,true)
	_text("Health and resources fully restored",130,604,380,16,MINT)
	_panel(Rect2(583,472,661,213),Color("0a1528e9"))
	var ids: Array = d.roster
	var width := 640.0/ids.size()
	var unspent := 0
	for i in ids.size():
		var id: String = ids[i]
		unspent += game.build_for(id).remaining()
		var job: String = d.heroes[id].job
		var x := 594+(i+0.5)*width
		_portrait(job,x-8,438,minf(1.7,width/178.0))
		_text(job if id=="Hero" else id,x-width/2,497,width,24,PAPER,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text("Level %d" % game.level(id),x-width/2,533,width,15,MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text(Progression.progress(d.heroes[id].xp),x-width/2,558,width,14,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var manage := "Manage party" if not unspent else "Manage party   ·   %d pts left" % unspent
	button(canvas,"Prepare",manage,Rect2(615,606,280,48),_go.bind("Party"))
	button(canvas,"Train","Visit trainer",Rect2(920,606,288,48),_go.bind("Trainer"))

func _quest() -> void:
	game.quest()
	_render()

func _map() -> void:
	_panel(Rect2(36,120,1208,564),Color("0b1828bc"))
	_text("The eastern road",70,143,900,36,PAPER,true)
	_text("Choose a destination   ·   Revisit cleared areas to earn more gold and experience",71,202,1120,17)
	var path := Line2D.new()
	path.width = 3
	path.default_color = Color("c5ac77")
	canvas.add_child(path)
	for i in 5:
		var x := 166+i*236
		var y := 380 if i%2==0 else 305
		path.add_point(Vector2(x,y))
		var key: String = "" if i==0 else Region.SITES.keys()[i-1]
		var open := not key or game.available(key)
		var info: Dictionary = Region.SITES.get(key,{})
		_panel(Rect2(x-38,y-38,76,76))
		_mark(["Camp","Battle","Battle","Elite","Boss"][i],x,y,GOLD if open else MUTED,44)
		var title: String = info.get("title","Greenvale")
		var visit := _select_site.bind(key) if key else _go.bind("Village")
		var item := button(canvas,"Visit"+key,title,Rect2(x-108,y+57,216,47),visit,open and key not in game.data.cleared and i>0)
		item.disabled = not open
		var detail := "Village   ·   Rest"
		if key:
			detail = "%d fights   ·   Up to %d" % [Region.fight_count(key),Region.capacity(key)]
			if not open:
				detail = ["","Accept the quest","Return to Mira","Clear Alderwood","Clear the mines"][i]
		_text(detail,x-110,y+113,220,15,IVORY if open else MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if key and open:
			var wins := 0
			for stage in Region.route(key):
				wins += int(game.completed(key,stage))
			_text("%d / %d stages cleared" % [wins,Region.route(key).size()],x-110,y+145,220,14,MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if key == "road":
				var title_vault := "The Sunken Vault" + ("   ✓" if game.completed(key,"vault") else "")
				button(canvas,"Visitvault",title_vault,Rect2(x-108,532,216,44),_select_site.bind(key,"vault"))
				_text("Optional   ·   10 fights   ·   Up to 2",x-125,579,250,14,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _select_site(key: String, entrance := "main") -> void:
	site = key
	mission = entrance
	team = game.data.roster.slice(0,Region.capacity(key,entrance))
	_go("Deploy")

func _deploy() -> void:
	var info := Region.mission(site,mission)
	_panel(Rect2(36,120,1208,565))
	_text(info.title if mission=="main" else info.name,70,135,650,32,PAPER,true)
	var limit := Region.capacity(site,mission)
	_text("Deploy in order, front first   ·   %d / %d" % [team.size(),limit],770,146,430,17,MINT).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var stages := Region.route(site,mission)
	var gold := 0
	var xp := 0
	var enemies := []
	for i in stages.size():
		var stage := Region.mission(site,stages[i])
		var count: int = stage.waves.size()
		gold += count*stage.gold
		xp += count*stage.xp
		var title := "%d.  %s   ·   Lv %d   ·   %d %s" % [i+1,stage.name,stage.level,count,"fight" if count==1 else "fights"]
		_text(title,72+i*384,198,380,16,MINT if game.completed(site,stages[i]) else IVORY)
		for wave in stage.waves:
			for foe in wave:
				var enemy: String = stage.get("titles",{}).get(foe,foe)
				if enemy not in enemies:
					enemies.append(enemy)
	var total := Region.fight_count(site,mission)
	_text("%d fights   ·   Full run   ·   %d gold and %d base XP" % [total,gold,xp],72,251,535,16,GOLD)
	_text("Foes   ·   "+", ".join(enemies),610,251,590,16,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in game.data.heroes.size():
		var id: String = game.data.roster[i]
		var job: String = game.data.heroes[id].job
		var x: int = 76+i*285
		_portrait(job,x+120,433,0.96)
		_text("%s   ·   Lv %d" % [job if id=="Hero" else id,game.level(id)],x,447,240,21,PAPER,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var label_text := "Add" if id not in team else "%d   ·   Remove" % (team.find(id)+1)
		var item := button(canvas,id,label_text,Rect2(x,504,240,43),_pick.bind(id),id in team)
		item.disabled = id not in team and team.size() >= limit
	if mission == "vault":
		_text("Optional dungeon   ·   Bring a companion. Limited recovery between fights. Defeat resets the dungeon but keeps your rewards.",76,552,1130,15,MINT)
	else:
		_text("Start at fight 1 each visit. Your party recovers fully between stages. You keep rewards earned before defeat.",76,552,1130,15,MINT)
	button(canvas,"Back","World map",Rect2(76,595,240,52),_go.bind("World map"))
	button(canvas,"Enter","Start   ·   Fight 1 of %d" % total,Rect2(791,595,405,52),_enter,true).disabled = team.is_empty()

func _pick(id: String) -> void:
	if id in team:
		team.erase(id)
	else:
		team.append(id)
	_render()

func _enter() -> void:
	if game.deploy(site,team,mission):
		launch.emit()

func _skills() -> void:
	var training := tab=="Trainer"
	var hero: Dictionary = game.data.heroes[selected]
	var build := game.build_for(selected)
	if not training:
		var tabs := {"Build":"Build","Skills":"Skill priority","Attributes":"Attributes   ·   %d pts" % build.remaining()}
		var x := 422
		for key in tabs:
			button(canvas,key,tabs[key],Rect2(x,126,262,40),_set_party_tab.bind(key),party_tab==key)
			x += 270
		if party_tab == "Build":
			var editor := preload("res://app/story/build_editor.gd").new()
			canvas.add_child(editor)
			editor.open(self)
			return
	_panel(Rect2(36,120,348,566))
	_panel(Rect2(405,120,839,566) if training else Rect2(405,174,839,512))
	_text("Companions",64,143,290,26,PAPER,true)
	for i in game.data.heroes.size():
		var id: String = game.data.roster[i]
		var job: String = game.data.heroes[id].job
		var y: int = 210+107*i
		_portrait(job,89,y+71,0.59)
		button(canvas,id,"%s   ·   Lv %d" % [job if id=="Hero" else id,game.level(id)],Rect2(145,y,211,44),_select.bind(id),selected==id)
		_text("%s   ·   %s" % [job,Progression.progress(game.data.heroes[id].xp)],150,y+44,220,14,MINT)
		_text("%d points left" % game.build_for(id).remaining(),150,y+67,220,14,GOLD)
	if training:
		_text("Skill trainer",437,143,650,29,PAPER,true)
	elif party_tab == "Attributes":
		_attributes(build)
		return
	var hint := "The selected hero must qualify. One purchase unlocks the skill for all eligible heroes." if training else "New skills go first. Click Auto to reserve a skill for manual orders."
	_text(hint,437,193,775,16,MUTED)
	var keys: Array = game.rules.keys() if training else hero.bar.duplicate()
	if training:
		keys.sort_custom(func(a,b): return Progression.tier(a).gold < Progression.tier(b).gold)
	else:
		for key in game.data.learned:
			if key not in keys:
				keys.append(key)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(433,253)
	scroll.size = Vector2(792,410)
	canvas.add_child(scroll)
	var list := Control.new()
	scroll.add_child(list)
	var row := 0
	for key in keys:
		if not game.eligible(build,key):
			continue
		var rule: SkillRule = game.rules[key]
		var y := row*(96 if training else 81)
		var icon := Icon.new()
		icon.visual = rule.skill.visual
		icon.position = Vector2(26,y+32)
		list.add_child(icon)
		caption(list,rule.skill.title,Rect2(63,y,410,29),IVORY,18,true)
		var detail := Details.summary(build.tuned(rule.skill),rule)
		var description := caption(list,detail,Rect2(63,y+27,441,32),MUTED,13)
		description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		description.size.x = 441
		description.mouse_filter = Control.MOUSE_FILTER_PASS
		description.tooltip_text = detail
		if training:
			var tier := Progression.tier(key)
			var lock := game.training_lock(key,selected)
			var required := "Hollow Keep" if tier.quest else "Lv %d" % tier.level
			var color: Color = [MINT,BLUE,PURPLE,GOLD][Progression.TIERS.find(tier)]
			caption(list,"%s   ·   %s   ·   %d gold" % [tier.name,required,tier.gold],Rect2(63,y+56,440,22),color,14)
			var title := lock if lock else "Learn   ·   %d gold" % tier.gold
			var buy := button(list,key,title,Rect2(508,y+15,245,46),_buy.bind(key),lock.is_empty())
			buy.disabled = not lock.is_empty()
		else:
			var equipped: bool = key in hero.bar
			if equipped:
				button(list,"Mode"+key,"Manual" if key in hero.manual else "Auto",Rect2(521,y+9,101,44),_toggle.bind(key,true))
			var equip := button(list,key,"Remove" if equipped else "Equip",Rect2(631,y+9,117,44),_toggle.bind(key,false),not equipped)
			equip.disabled = not equipped and hero.bar.size() >= Campaign.ACTIVE_SLOTS
		row += 1
	list.custom_minimum_size = Vector2(755,row*(96 if training else 81))

func _set_party_tab(value: String) -> void:
	party_tab = value
	_switch_tab()

func _adjust(key: String, step: int) -> void:
	if game.adjust_attribute(selected,key,step):
		_render()

func _attributes(build: Campaign.Setup.Build) -> void:
	_text("Spend points with + or refund a rank with −. Changes save automatically.",437,193,775,16,MUTED)
	var count := Rows.draw_rows(self,canvas,build,Vector2(437,251),_adjust,385)
	var y := 276 + count*32
	_text("Skill scaling",437,y,450,22,PAPER,true)
	_text("Status",1074,y,135,14,MINT)
	var hero: Dictionary = game.data.heroes[selected]
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(437,y+48)
	scroll.size = Vector2(778,610-y)
	canvas.add_child(scroll)
	var list := Control.new()
	scroll.add_child(list)
	var row := 0
	for key in game.rules:
		if not game.eligible(build,key):
			continue
		var skill := build.tuned(game.rules[key].skill)
		var detail := Rows.description(skill)
		if detail.is_empty():
			continue
		var equipped: bool = key in hero.bar
		var icon := Icon.new()
		icon.visual = skill.visual
		icon.position = Vector2(17,row+21)
		icon.scale = Vector2.ONE*0.72
		list.add_child(icon)
		caption(list,skill.title,Rect2(45,row,205,42),IVORY if equipped else MUTED,15)
		var scaling := caption(list,"",Rect2(255,row,365,42),GOLD,14)
		scaling.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		scaling.text = detail
		var status := "Equipped" if equipped else "Learned" if key in game.data.learned else "Unlearned"
		caption(list,status,Rect2(637,row,115,42),MINT if equipped else MUTED,14)
		row += maxi(44,ceili(scaling.get_minimum_size().y)+4)
	list.custom_minimum_size = Vector2(754,row)

func _select(id: String) -> void:
	selected = id
	_render()

func _buy(key: String) -> void:
	feedback.play("learn" if game.buy(key,selected) else "reject")
	_render()

func _toggle(key: String, manual: bool) -> void:
	game.toggle(selected,key,manual)
	_render()
