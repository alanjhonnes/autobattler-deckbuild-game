extends Control

signal menu
const Run = preload("res://expedition/run.gd")
const Atlas = preload("res://expedition/atlas.gd")
const World = Run.World
const Screen = preload("res://app/screen.gd")
const Knowledge = preload("res://app/skill_knowledge.gd")
const BATTLE = preload("res://app/battle.tscn")
const GOLD := Color("efc37b")
const MINT := Color("73ddc6")
const INK := Color("0b1524")
const PALE := Color("f4eddb")
const DIM := Color("acbfd2")
const RED := Color("ff998d")
var game := Run.new()
var knowledge: Knowledge
var speed := 1
var ui: Screen
var fight: Control
var atlas: Atlas
var side: VBoxContainer
var selected := -1
var inspected := ""
var editing := false
var failure := false
var config_seed := randi_range(1,999999999)
var count := 32
var difficulty := 0
var flags := []
var starter := "Warrior"
var starting_secondary := ""
var extra := ""
var scroll := 0
var loadout_scroll := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_resize)
	_render()

func _resize() -> void:
	if not fight or failure:
		_render()

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _panel(x: float,y: float,w: float,h: float) -> VBoxContainer:
	var base := Panel.new()
	base.position = Vector2(x,y)
	base.size = Vector2(w,h)
	base.add_theme_stylebox_override("panel",ui.frame(Color("121f32"),Color("33465e"),10))
	ui.add_child(base)
	var viewport := ScrollContainer.new()
	viewport.position = Vector2(18,16)
	viewport.size = Vector2(w-36,h-32)
	viewport.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewport.follow_focus = true
	base.add_child(viewport)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",9)
	viewport.add_child(col)
	return col

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	return row

func _text(parent: Control,value: String,color := PALE,px := 16) -> Label:
	var line := Label.new()
	line.text = value
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_theme_color_override("font_color",color)
	line.add_theme_font_size_override("font_size",px)
	if px >= 23:
		line.add_theme_font_override("font",ui.serif)
	parent.add_child(line)
	return line

func _action(parent: Control,value: String,action: Callable,lit := false) -> Button:
	var item := Button.new()
	item.text = value
	item.tooltip_text = value
	item.custom_minimum_size.y = 38
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.clip_text = true
	item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size",16)
	ui.style(item,lit)
	parent.add_child(item)
	item.pressed.connect(action)
	return item

func _options(parent: Control,list: Array,current: String,action: Callable) -> void:
	var picker := OptionButton.new()
	for value in list:
		picker.add_item(value)
	picker.select(list.find(current))
	picker.custom_minimum_size.y = 38
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	picker.item_selected.connect(func(i): action.call(list[i]))
	parent.add_child(picker)

func _render() -> void:
	if ui:
		remove_child(ui)
		ui.queue_free()
	ui = Screen.new()
	add_child(ui)
	ui.fit_screen(800,1320)
	var bg := ColorRect.new()
	bg.color = INK
	bg.size = ui.size
	ui.add_child(bg)
	var w := ui.size.x
	var h := ui.size.y
	ui.caption(ui,"HOLLOW CROSSING     /     EXPEDITION",Rect2(30,10,440,42),GOLD,16)
	if not failure:
		ui.button(ui,"Menu","Main menu",Rect2(w-164,13,140,38),menu.emit)
	if game.blocked or failure:
		var box := _panel(w/2-260,h/2-110,520,220)
		if game.blocked:
			_text(box,"Expedition unavailable",GOLD,26)
			_text(box,"Neither checkpoint could be safely loaded. Your saves have been preserved.")
		else:
			_text(box,"Could not write checkpoint",RED,23)
			_text(box,"Check available disk space. Retry to continue without losing this result.")
			_action(box,"Retry save",_save,true)
		return
	if game.phase == "setup":
		_setup()
	elif game.phase == "fight":
		_battle()
	elif editing or game.phase == "camp":
		_party()
	elif game.phase in ["defeat","victory","legacy","reward"]:
		_summary()
	else:
		_map()

func _save() -> void:
	failure = not game.save()
	if fight and not failure:
		if game.phase == "fight":
			ui.hide()
			fight.show()
			fight.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			_leave_fight()
		return
	_render()

func _setup() -> void:
	var x := (ui.size.x-1240)/2
	var y := (ui.size.y-670)/2
	var left := _panel(x,y,382,670)
	var mid := _panel(x+398,y,430,670)
	var right := _panel(x+844,y,396,670)
	_text(left,"Into the Hollow",GOLD,30)
	_text(left,"Start at the rim. Defeat the heart before corruption consumes the world.",DIM)
	_text(left,"WORLD SEED",MINT,13)
	var row := _row(left)
	var seed_box := LineEdit.new()
	seed_box.text = str(config_seed)
	seed_box.max_length = 9
	seed_box.size_flags_horizontal = SIZE_EXPAND_FILL
	seed_box.text_changed.connect(func(v): config_seed = clampi(v.to_int(),1,2000000000))
	row.add_child(seed_box)
	_action(row,"Randomize",func(): config_seed = randi_range(1,999999999); _render())
	_text(left,"MAP SIZE",MINT,13)
	var sizes := []
	for i in range(24,41):
		sizes.append("%d nodes" % i)
	_options(left,sizes,"%d nodes" % count,func(s): count = s.to_int(); _render())
	_text(left,"DIFFICULTY",MINT,13)
	_options(left,World.DIFFICULTY,World.DIFFICULTY[difficulty],func(s): difficulty = World.DIFFICULTY.find(s); _render())
	_text(left,"STARTING HERO",MINT,13)
	var options := []
	for id in Run.CLASSES:
		if id in Run.STARTERS or id in game.profile:
			options.append(id)
	_options(left,options,starter,func(s): starter = s; starting_secondary = ""; extra = ""; _render())
	var schools := game.starting_secondaries(starter)
	if starting_secondary not in schools:
		starting_secondary = ""
	if schools:
		_text(left,"SECONDARY PROFESSION",MINT,13)
		_options(left,["None"] + schools,starting_secondary if starting_secondary else "None",func(s):
			starting_secondary = "" if s == "None" else s
			extra = ""
			_render())
	var temp := game.starting_party(starter, starting_secondary)
	var keys := [""]
	keys.append_array(game.starting_skills(temp,starter))
	if extra not in keys:
		extra = ""
	var picks := ["Standard loadout"]
	for key in keys.slice(1):
		var spare := " (spare copy)" if key == Run.STARTER_HEALS.get(starter, "") else ""
		picks.append(temp.skills[key].skill.title + spare)
	if picks.size()>1:
		_text(left,"DISCOVERED SKILL",MINT,13)
		_options(left,picks,picks[keys.find(extra)],func(s): extra = keys[picks.find(s)]; _render())
	game.apply_legacy(temp, starter, extra)
	_text(left,"Starting skills   ·   " + _bar(temp.setup,starter),DIM)
	_text(mid,"Choose challenges",GOLD,27)
	_text(mid,"Each challenge expands reward choices. Ancient Power counts after a guardian victory.",DIM)
	for i in 5:
		_action(mid,("✓   " if i in flags else "+   ") + World.MODS[i],_toggle.bind(i),i in flags)
		_text(mid,World.DETAILS[i],DIM,15)
	_text(mid,"No permanent stat bonuses. A defeat ends this run.",RED,15)
	_text(right,"Expedition rules",GOLD,27)
	var limit := World.budget(count,difficulty,flags)
	_text(right,"%d Threat" % limit,MINT,32)
	_text(right,"Each completed stop adds one point. At the limit you must face the final boss. Challenge it earlier by opening a path to the center.")
	var base := 2 + flags.size() - int(3 in flags)
	_text(right,"%d skill choices per battle" % base,GOLD,19)
	_text(right,"Choose one of up to %d permanent unlocks on victory. Elites and corruption each add a skill option." % base,DIM)
	if 3 in flags:
		_text(right,"Defeat a guardian for one more skill choice on later stops and one more victory option.",MINT,15)
	_text(right,"Your legacy",GOLD,23)
	_text(right,"Discoveries and milestones survive defeat. New heroes, skills and training options expand future runs.",DIM)
	_action(right,"Begin Expedition",_begin,true)
	_text(right,_legacy(),MINT,14)

func _legacy() -> String:
	var names := PackedStringArray()
	for key in game.profile:
		match key:
			"Crown": names.append("Crown   ·   events can offer a refuge")
			"Rescuer": names.append("Rescuer   ·   hire companions at treasure caches")
			"Cross-training": names.append("Cross-training   ·   basic secondary professions")
			_: names.append(game.party.skills[key].skill.title if game.party.skills.has(key) else key)
	return "\n".join(names) if names else "No discoveries yet."

func _toggle(i: int) -> void:
	if i in flags:
		flags.erase(i)
	else:
		flags.append(i)
	_render()

func _begin() -> void:
	game.start(config_seed,count,difficulty,flags,starter,extra,starting_secondary)
	selected = -1
	inspected = starter
	_save()

func _map() -> void:
	var w := ui.size.x
	var h := ui.size.y
	var world := game.world
	ui.caption(ui,"Seed %d    ·    %s    ·    %d nodes" % [world.world_seed,World.DIFFICULTY[world.difficulty],world.boss],Rect2(434,8,430,46),DIM)
	ui.button(ui,"Party","Party   ·   Lv %d" % game.party.setup.level,Rect2(w-318,13,142,38),_edit)
	atlas = Atlas.new()
	atlas.position = Vector2(20,66)
	atlas.size = Vector2(w-423,h-130)
	atlas.game = game
	atlas.picked.connect(_select)
	ui.add_child(atlas)
	ui.button(ui,"Center","Recenter",Rect2(20,h-53,112,40),atlas.center)
	ui.caption(ui,"Wheel to zoom   ·   Right-drag to pan   ·   B Battle    E Elite    + Recruit    C Camp    T Treasure    ? Event",Rect2(148,h-52,w-546,38),DIM,14)
	side = _panel(w-388,66,368,h-88)
	if not game.available(selected):
		for id in world.sites.size():
			if game.available(id):
				selected = id
				break
	_select(selected)

func _select(id: int) -> void:
	selected = id
	atlas.selected = id
	atlas.queue_redraw()
	_clear(side)
	side.get_parent().scroll_vertical = 0
	var world := game.world
	var site := world.sites[id]
	var rank := world.tier(game.threat)
	_text(side,"THREAT   %d / %d    ·    %s" % [game.threat,world.limit,["Clear","Stirring","Spreading","Overwhelmed","Cataclysm"][rank]],RED if rank else MINT,15)
	var row := _row(side)
	for i in world.limit:
		var tick := ColorRect.new()
		tick.custom_minimum_size.y = 7
		tick.size_flags_horizontal = SIZE_EXPAND_FILL
		tick.color = RED if i<game.threat else Color("79506a") if world.tier(i+1)>world.tier(i) else Color("30425b")
		row.add_child(tick)
	if game.message:
		_text(side,game.message,MINT,14)
	_text(side,world.title(id),GOLD,26)
	_text(side,World.BIOMES[site.region] if id!=world.boss else "Central stronghold",Atlas.COLORS[site.region],18)
	if world.corrupted(id,game.threat):
		_text(side,"Corrupted   ·   +25% power, faster attacks and an extra reward option",RED,15)
	if game.threat == world.limit:
		_text(side,"The world has fallen. Face the Heart now.",RED)
	elif id != world.boss and world.tier(game.threat+1)>rank:
		_text(side,"After this stop: " + ("forced final battle" if rank==3 else "all enemies grow stronger"),RED)
	_action(side,"Fight now" if id==world.boss else "Enter   ·   +1 Threat",_commit.bind(id,game.revision),true)
	if site.kind in ["Battle","Elite","Boss"]:
		_text(side,"GLOBAL TIER %d   ·   +%d%% power   ·   +%d%% HP scaling" % [rank,14*rank,9*rank],DIM,13)
		if world.difficulty:
			_text(side,"%s   ·   +%d%% power" % [World.DIFFICULTY[world.difficulty],9*world.difficulty],DIM,14)
		if site.kind == "Boss" and id != world.boss and 3 in world.mods:
			_text(side,"Ancient Power   ·   +30% guardian power",RED,15)
		var stages := game.combat_route(id)
		_text(side,"%d fights in this arena" % stages.size(),MINT,17)
		for index in stages.size():
			var encounter: EncounterDefinition = stages[index]
			_text(side,"%d / %d   ·   %s" % [index+1,stages.size(),encounter.title],GOLD,15)
			_text(side,Run.Encounters.scout(encounter),PALE,15)
	elif site.kind == "Camp":
		_text(side,"Restore the whole roster, reset cooldowns and swap reserves. One visit only.")
	elif site.kind == "Event":
		_text(side,game.event_text(id))
	if site.kind != "Camp":
		_text(side,"VICTORY UNLOCKS" if id == world.boss else "CHOOSE ONE REWARD",DIM,13)
		var rewards := PackedStringArray()
		for offer in game.choices(id):
			if offer.begins_with("Recruit "):
				var candidate: CombatantDefinition = Run.Party.CATALOG.playable()[offer.trim_prefix("Recruit ")]
				var names := PackedStringArray()
				for rule in candidate.priorities:
					names.append(rule.skill.title)
				var source := "Rescue" if site.kind == "Battle" else "Recruit"
				rewards.append("%s %s  ·  %s" % [source,candidate.title,", ".join(names)])
			else:
				rewards.append(game.describe(offer))
		_text(side,"\n".join(rewards),MINT,15)
	_text(side,"OPEN ROUTES",DIM,13)
	for other in world.sites.size():
		if game.available(other) and other != id:
			_action(side,world.title(other)+"  ·  "+World.BIOMES[world.sites[other].region],_select.bind(other))

func _commit(id: int, expected := -1) -> void:
	if game.commit(id,expected):
		selected = -1
		_save()

func _battle() -> void:
	ui.hide()
	fight = BATTLE.instantiate()
	fight.expedition_party = game.party
	fight.route = game.combat_route(game.node)
	fight.preview_arena = preload("res://content/arenas/forest.tres") if game.commitment.arena == "forest" else preload("res://content/arenas/waystation.tres")
	if game.commitment.arena == "ashlands":
		var ash := preload("res://content/arenas/waystation.tres").duplicate()
		ash.id = &"ashlands"
		ash.sky = preload("res://expedition/ash_sky.gdshader")
		ash.firefly_tint = Color("ff9243")
		fight.preview_arena = ash
	fight.knowledge = knowledge
	fight.open_menu.connect(menu.emit)
	fight.expedition_discovery.connect(_discover)
	fight.expedition_result.connect(_result)
	add_child(fight)
	fight.set_speed(speed)

func _discover(id: StringName) -> void:
	if game.discover(String(id)) and not game.save():
		_block_battle()

func _block_battle() -> void:
	failure = true
	fight.process_mode = Node.PROCESS_MODE_DISABLED
	fight.hide()
	_render()

func _result(state: BattleState) -> void:
	if game.resolve(state):
		speed = fight.speed
		if failure or not game.save():
			_block_battle()
			return
		var next := Button.new()
		next.text = "Continue"
		next.position = Vector2(size.x/2-96,size.y*0.76)
		next.size = Vector2(192,46)
		ui.style(next,true)
		next.pressed.connect(_leave_fight)
		fight.add_child(next)

func _leave_fight() -> void:
	remove_child(fight)
	fight.queue_free()
	fight = null
	if failure:
		_save()
	else:
		_render()

func _summary() -> void:
	var box := _panel(ui.size.x/2-264,88,528,ui.size.y-156)
	var done := game.phase in ["victory","defeat"]
	var title := game.world.title(game.node)
	if done:
		title = "The Heart falls" if game.phase == "victory" else "Expedition lost"
	_text(box,title,GOLD,32)
	var level := game.final_level if done else game.party.setup.level
	_text(box,"Party level %d    ·    %d guardians    ·    %d / %d Threat" % [level,game.guardians,game.threat,game.world.limit],DIM)
	if done:
		_text(box,"Your legacy",MINT,24)
		_text(box,_legacy())
		_text(box,"The next expedition begins with a new world and a fresh party.",DIM)
		_action(box,"New Expedition",_new_run,true)
		return
	if game.message:
		_text(box,game.message,MINT)
	if game.world.sites[game.node].kind == "Event":
		_text(box,game.event_text(game.node),DIM)
	if game.offers == ["Complete"]:
		_text(box,"All starting options unlocked",MINT,23)
	else:
		_text(box,"Choose a permanent unlock" if game.phase=="legacy" else "Choose one reward",PALE,23)
	for option in game.offers:
		_action(box,game.describe(option),_claim.bind(option,game.revision))
		if option.begins_with("Recruit "):
			var candidate: CombatantDefinition = Run.Party.CATALOG.playable()[option.get_slice(" ",1)]
			var names := PackedStringArray()
			for rule in candidate.priorities:
				names.append(rule.skill.title)
			_text(box,", ".join(names) + "   ·   Passive " + candidate.primary.passive.title,DIM,14)
		elif option.begins_with("Take "):
			var skill: SkillDefinition = game.party.skills[option.get_slice(" ",1)].skill
			_text(box,skill.profession.title if skill.profession else "All professions",DIM,14)

func _new_run() -> void:
	game.phase = "setup"
	config_seed = randi_range(1,999999999)
	_render()

func _claim(option: String, expected := -1) -> void:
	if game.claim(option,expected):
		_save()

func _edit() -> void:
	editing = true
	_render()

func _bar(setup, hero: String) -> String:
	var names := PackedStringArray()
	for key in setup.bars[hero]:
		names.append(setup.rules[key].skill.title)
	return ", ".join(names) if names else "Basic attack"

func _party() -> void:
	var roster := game.party
	var setup := roster.setup
	var camping := game.phase == "camp"
	if not inspected in setup.formation:
		inspected = roster.active[0]
	var width := ui.size.x
	var h := ui.size.y-94
	var left := _panel(20,66,314,h)
	var mid := _panel(348,66,440,h)
	var right := _panel(802,66,width-822,h)
	_text(left,"Camp" if camping else "Company",GOLD,28)
	_text(left,"Level %d   ·   %d XP" % [setup.level,roster.xp],MINT)
	_action(left,"Leave camp" if camping else "Return to atlas",_back,true)
	_text(left,"Restored. Choose a reserve to swap." if camping else "Swap reserves at a camp.",DIM)
	for group in ["ACTIVE","RESERVES"]:
		_text(left,group,DIM,13)
		for hero in setup.formation:
			if (hero in roster.active) != (group == "ACTIVE"):
				continue
			var hp: int = setup.builds[hero].stats_for(setup.roster[hero]).max_health
			var health: int = int(roster.vitals.get(hero,[hp])[0])
			_action(left,"%s    %d / %d" % [setup.hero_name(hero),health,hp],_inspect.bind(hero),hero == inspected)
	left.get_parent().set_deferred("scroll_vertical",scroll)
	left.get_parent().get_v_scroll_bar().value_changed.connect(func(v): scroll = int(v))
	var build := setup.builds[inspected]
	_text(mid,setup.hero_name(inspected),GOLD,26)
	if camping and inspected not in roster.active:
		_text(mid,"Replace an active hero",MINT)
		for hero in roster.active:
			_action(mid,setup.hero_name(hero),_swap.bind(hero))
	_text(mid,"SECONDARY PROFESSION",DIM,13)
	var schools := ["None"]
	for id in Run.CLASSES:
		if id != String(build.primary.id) and (id in game.training or ("Cross-training" in game.profile and id in Run.STARTERS)):
			schools.append(id)
	_options(mid,schools,String(build.secondary.id) if build.secondary else "None",_secondary)
	var weapons := []
	for weapon in build.weapon_options():
		weapons.append(String(weapon.id))
	_options(mid,weapons,String(build.equipped.id),_weapon)
	var stats := build.stats_for(setup.roster[inspected])
	_text(mid,stats.attack_summary(),DIM,13)
	_text(mid,"%d armor   ·   +%d energy/s" % [stats.get_value(CombatStat.Type.ARMOR), stats.get_value(CombatStat.Type.ENERGY_REGEN)],DIM,13)
	_text(mid,"Attributes   ·   %d points free" % build.remaining(),MINT)
	for key in build.attributes():
		var row := _row(mid)
		_text(row,"%s  %d" % [key,build.ranks.get(key,0)])
		for delta in [-1,1]:
			var btn := _action(row,"−" if delta<0 else "+",_rank.bind(key,delta))
			btn.size_flags_horizontal = SIZE_SHRINK_END
			btn.custom_minimum_size.x = 42
	_text(mid,"PASSIVE",GOLD,13)
	var options := setup.passive_options(inspected)
	if options.size() == 1:
		_text(mid,"Empty   ·   Defeat a guardian to earn " + build.primary.passive.title + ".",DIM,14)
	else:
		var picker := preload("res://party/passive_picker.gd").new(setup, inspected, _save)
		picker.custom_minimum_size.y = 38
		mid.add_child(picker)
	_text(mid,build.primary.passive.describe(),DIM,14)
	_text(mid,"SKILL PRIORITY",DIM,13)
	for key in setup.bars[inspected]:
		var row := _row(mid)
		var skill: SkillDefinition = setup.rules[key].skill
		_text(row,skill.title)
		_action(row,"Auto" if key not in setup.reserved else "Manual",_manual.bind(key))
		_action(row,"First",_first.bind(key))
		_action(row,"Remove",_remove.bind(key))
	_text(right,"Shared skills",GOLD,26)
	_text(right,"Equipping a copy transfers it from its current owner. Its cooldown follows it.",DIM)
	for key in setup.rules:
		var owner := setup.owner(key)
		if owner == inspected:
			continue
		var skill: SkillDefinition = setup.rules[key].skill
		var reason := setup.restriction(inspected,key)
		var nameplate := setup.hero_name(owner) if owner else "Free"
		var button := _action(right,skill.title+"   ·   "+nameplate,_equip.bind(key))
		button.disabled = not reason.is_empty()
		if reason:
			_text(right,reason,DIM,13)
	right.get_parent().set_deferred("scroll_vertical",loadout_scroll)
	right.get_parent().get_v_scroll_bar().value_changed.connect(func(v): loadout_scroll = int(v))

func _inspect(hero: String) -> void:
	inspected = hero
	loadout_scroll = 0
	_render()

func _swap(hero: String) -> void:
	if game.phase == "camp" and inspected not in game.party.active:
		game.party.active[game.party.active.find(hero)] = inspected
		_save()

func _secondary(id: String) -> void:
	game.party.setup.set_secondary(inspected,"" if id == "None" else id)
	_save()

func _weapon(id: String) -> void:
	game.party.setup.set_weapon(inspected,id)
	_save()

func _rank(key: String,step: int) -> void:
	if game.party.setup.builds[inspected].adjust(key,step):
		_save()

func _manual(key: StringName) -> void:
	game.party.setup.toggle_manual(key)
	_save()

func _first(key: StringName) -> void:
	game.party.setup.equip(inspected,key,0)
	_save()

func _remove(key: StringName) -> void:
	game.party.setup.unequip(key)
	_save()

func _equip(key: StringName) -> void:
	if game.party.setup.equip(inspected,key):
		_save()

func _back() -> void:
	editing = false
	game.phase = "atlas"
	_save()

func _unhandled_input(event: InputEvent) -> void:
	if not fight and not failure and event.is_action_pressed("ui_cancel"):
		if editing or game.phase=="camp":
			_back()
		else:
			menu.emit()
