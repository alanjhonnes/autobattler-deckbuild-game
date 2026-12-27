extends RefCounted

const Campaign = preload("res://story/campaign.gd")
const Session = preload("res://app/story/session.gd")

func _attributes(t) -> void:
	var game := Campaign.new()
	game.start("Warrior")
	var initial := game.build_for("Hero")
	t.check(initial.ranks.is_empty() and initial.remaining() == 13,"no automatic ranks")
	var old := game.data.duplicate(true)
	old.heroes.Hero.erase("attributes")
	t.check(game.valid(old),"legacy campaign without ranks")
	game.data = old
	t.check(not game.adjust_attribute("Hero","Devotion",1),"only profession attributes")
	for i in 4:
		t.check(game.adjust_attribute("Hero","Strength",1),"spend available points")
	t.check(not game.adjust_attribute("Hero","Tactics",1),"reject overspending")
	t.check(game.adjust_attribute("Hero","Strength",-1) and game.adjust_attribute("Hero","Tactics",1),"free respec")
	var invalid := game.data.duplicate(true)
	invalid.heroes.Hero.attributes.Strength = 9
	t.check(not game.valid(invalid),"reject overspent save")
	game.quest()
	game.deploy("road",["Hero"])
	t.check(not game.adjust_attribute("Hero","Strength",-1),"committed build locked")
	t.check(game.encounter().party[0].ranks == {"Strength":3,"Tactics":1},"custom combat ranks")

func _missions(t) -> void:
	var game := Campaign.new()
	game.start("Ranger")
	game.quest()
	t.check(not game.deploy("road",["Hero"],"missing"),"reject unknown encounter")
	for site in Campaign.Region.SITES:
		for key in Campaign.Region.ENCOUNTERS[site]:
			if key == "main":
				continue
			t.check(game.deploy(site,["Hero"],key),"select optional encounter "+key)
			var info := game.current_mission()
			for i in info.waves.size():
				var snapshot: Dictionary = JSON.parse_string(JSON.stringify(game.data))
				t.check(game.valid(snapshot) and snapshot.mission == key,"saved encounter "+key)
				game.data = snapshot
				var state := BattleState.new(game.encounter())
				state.outcome = "Victory"
				var wallet: int = game.data.gold
				game.resolve(game.data.attempt,state)
				t.check(game.data.gold == wallet+info.gold and game.victory.wave==i+1,"one reward per wave")
			t.check(game.completed(site,key) and not game.completed(site,"main"),"optional win preserves quest")
		game.data.cleared.append(site)
		if site == "road":
			game.quest()

func _progression(t) -> void:
	var curve = Campaign.Progression
	var thresholds := [0,100,250,475,800,1250]
	for i in range(1,thresholds.size()):
		t.check(curve.level(thresholds[i]-1)==i and curve.level(thresholds[i])==i+1,"level threshold %d" % i)
	t.check(curve.progress(249)=="149 / 150 XP" and curve.progress(250)=="0 / 225 XP","XP rollover")
	t.check(curve.level(999999)==20 and curve.progress(curve.start_xp(20))=="MAX","level cap")
	var game := Campaign.new()
	game.start("Warrior")
	game.data.gold = 690
	t.check(game.buy("sweep") and game.data.gold==660,"basic at level one")
	game._recruit("Garrick")
	t.check(game.data.heroes.Garrick.xp==250 and not game.buy("heavy_blow"),"selected hero must qualify")
	t.check(game.buy("heavy_blow","Garrick") and game.data.gold==580,"advanced at level three")
	game.toggle("Hero","heavy_blow")
	t.check("heavy_blow" in game.data.heroes.Hero.bar,"lower level hero shares training")
	game.data.heroes.Hero.xp = 799
	t.check(not game.buy("berserkers_fury"),"expert locked through level four")
	game.data.heroes.Hero.xp = 800
	t.check(game.buy("berserkers_fury") and game.data.gold==400,"expert at level five")
	t.check(not game.buy("charged_attack"),"signature requires victory")
	game.data.cleared.append("keep")
	t.check(game.buy("charged_attack") and game.data.gold==0,"master training")
	var path := "res://.godot/story_legacy_%d.json" % Time.get_ticks_usec()
	var legacy := game.data.duplicate(true)
	legacy.version = 1
	legacy.heroes.Hero.xp = 350
	legacy.heroes.Garrick.xp = 200
	legacy.learned.erase("charged_attack")
	Campaign.Store.write(path,legacy)
	var loaded := Campaign.new()
	t.check(loaded.load_slot(path) and loaded.data.heroes.Hero.xp==637 and loaded.level("Garrick")==3 and "berserkers_fury" in loaded.data.learned,"legacy level, partial XP and skills")
	t.check(loaded.save() and loaded.load_slot(path) and loaded.data.heroes.Hero.xp==637,"convert only once")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func run(t) -> bool:
	_progression(t)
	_attributes(t)
	_missions(t)
	for job in Campaign.Region.STARTERS:
		var opening := Campaign.new()
		opening.start(job)
		opening.quest()
		opening.deploy("road",["Hero"])
		var simulation := BattleSimulation.new(opening.encounter(),PriorityAI.new())
		simulation.advance(90.0)
		t.check(simulation.state.outcome == "Victory",job+" can clear the opening alone")
	var game := Campaign.new()
	game.path = "res://.godot/story_%d.json" % Time.get_ticks_usec()
	game.start("Cleric")
	game.quest()
	t.check(game.deploy("road",["Hero"]),"solo road")
	var fight := Session.new(game)
	var state := BattleState.new(fight.current(0))
	state.outcome = "Victory"
	fight.finish(0,state)
	game.quest()
	game.quest()
	game.adjust_attribute("Mira","Devotion",1)
	t.check(game.build_for("Hero").ranks.is_empty(),"same profession has independent ranks")
	t.check(game.data.gold == 35 and game.data.heroes.size() == 2,"quest claimed once")
	t.check(game.buy("quick_strike") and not game.buy("quick_strike") and not game.buy("mark"),"unique affordable purchases")
	for hero in game.data.heroes:
		game.toggle(hero,"quick_strike")
	game.toggle("Hero","quick_strike",true)
	t.check(not game.deploy("road",["Hero","Mira"]),"mission capacity")
	t.check(game.deploy("wood",["Hero","Mira"]),"two allies")
	var encounter := game.encounter()
	t.check(encounter.party[0].copy_ids[0] != encounter.party[1].copy_ids[0],"independent bindings")
	t.check(encounter.party[0].priorities[0].manual_only and not encounter.party[1].priorities[0].manual_only,"independent controls")
	state = BattleState.new(encounter)
	state.outcome = "Victory"
	state.units[1].health = 0
	game.resolve(game.data.attempt,state)
	t.check(game.data.heroes.Mira.xp > 0,"fallen ally earns XP")
	game.quest()
	var reserve: int = game.data.heroes.Rowan.xp
	t.check(game.deploy("mine",["Mira","Hero"]),"enter mines")
	for i in 3:
		state = BattleState.new(game.encounter())
		state.units[0].health = 99
		state.units[0].energy = 12.5
		state.units[0].loadout.slots[0].work_remaining = 2.5
		state.outcome = "Victory"
		var attempt: int = game.data.attempt
		t.check(game.resolve(attempt,state) and not game.resolve(attempt,state),"one result per battle")
	var gold: int = game.data.gold
	for i in 2:
		var loaded := Campaign.new()
		t.check(loaded.load_slot(game.path) and loaded.data.wave == 3,"resume fight four")
		game = loaded
		t.check(game.build_for("Mira").ranks.Devotion == 1 and game.build_for("Mira").remaining() > 10,"new points banked and ranks restored")
		state = BattleState.new(game.encounter())
		game.prepare(state)
		t.check(state.units[0].health == 99 and state.units[0].energy == 12.5 and state.units[0].loadout.slots[0].work_remaining == 2.5,"restore resources")
		t.check(game.data.gold == gold and game.data.heroes.Rowan.xp == reserve,"keep earnings and exclude reserves")
	state.outcome = "Defeat"
	game.resolve(game.data.attempt,state)
	t.check(game.data.gold == gold and not game.data.site and not game.data.vitals,"defeat returns to village")
	t.check(game.deploy("road",["Rowan"]),"return to an earlier area with one selected recruit")
	state = BattleState.new(game.encounter())
	t.check(state.units[0].health == state.units[0].max_health,"village fully restores returning heroes")
	var saved_path: String = game.path
	game.path = saved_path + "/missing/slot"
	state.outcome = "Victory"
	game.resolve(game.data.attempt,state)
	t.check(game.dirty and not game.deploy("road",["Hero"]),"write failure blocks progress")
	game.path = saved_path
	t.check(game.save() and game.data.gold == gold+20,"retry writes one set of rewards")
	var restored := Campaign.new()
	t.check(restored.load_slot(saved_path) and restored.data.roster == ["Hero","Mira","Rowan"],"save preserves recruitment order")
	var invalid := restored.data.duplicate(true)
	invalid.heroes.Hero.job = "Missing"
	t.check(not restored.valid(invalid),"reject unknown professions")
	Campaign.Store.write(saved_path,invalid)
	var fallback := Campaign.new()
	t.check(fallback.load_slot(saved_path) and fallback.recovered and fallback.data == restored.data,"recover valid backup")
	t.check(Campaign.Region.gain(100,1,5,4)>Campaign.Region.gain(100,1,5,1),"enemy level affects catch-up")
	t.check(Campaign.Region.gain(100,1,5,4)>Campaign.Region.gain(100,1,1,4),"roster level affects catch-up")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.path+suffix))
	return true
