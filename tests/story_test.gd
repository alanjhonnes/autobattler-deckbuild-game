extends RefCounted

const Campaign = preload("res://story/campaign.gd")
const Session = preload("res://app/story/session.gd")
const Preview = preload("res://app/story/build_preview.gd")

func _scaling_curves(t) -> void:
	var game := Campaign.new()
	game.start("Ranger")
	var build := game.build_for("Hero")
	build.choose("Warrior")
	build.ranks.Strength = 3
	var stats := build.stats_for(game.templates.Ranger)
	var dart := Preview.new(game.rules.venom_dart.skill,build,stats)
	var stacks := dart.role_index(SkillDefinition.Value.Role.STACKS)
	var poison := dart.series(stacks,"Wilderness Survival")
	t.check(poison.size()==21 and poison[0]==1 and poison[4]==1 and poison[5]==2 and poison[20]==3,"poison rounding and endpoints")
	var attack := Preview.new(game.rules.quick_strike.skill,build,stats)
	var curve := attack.series(attack.role_index(SkillDefinition.Value.Role.DAMAGE),"Marksmanship")
	var shot := Preview.new(game.rules.interrupt.skill,build,stats)
	var cooldown := shot.series(1,"Wilderness Survival")
	shot.ranks["Wilderness Survival"] = 1
	var refund := shot.comparison(1,"Wilderness Survival",-1)
	t.check(refund.change==-1 and refund.text.contains("7.88s → 8s"),"longer cooldown is a loss")
	for rank in [0,1,4,10,20]:
		build.ranks.Marksmanship = rank
		build.ranks["Wilderness Survival"] = rank
		var hit := build.tuned(game.rules.quick_strike.skill).effects[0] as DamageEffect
		t.check(curve[rank]==hit.damage_for(stats.attack_value()),"hybrid weapon hit holds Strength fixed")
		t.check(is_equal_approx(cooldown[rank],build.tuned(game.rules.interrupt.skill).cooldown),"cooldown matches combat")
	t.check(attack.ranks=={"Strength":3},"projection does not change ranks")

func _attributes(t) -> void:
	var game := Campaign.new()
	game.start("Warrior")
	var initial := game.build_for("Hero")
	t.check(initial.ranks.is_empty() and initial.remaining() == 13,"no automatic ranks")
	var old := game.data.duplicate(true)
	old.heroes.Hero.erase("attributes")
	t.check(not game.valid(old),"reject campaign without ranks")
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

func _build_editor(t) -> void:
	var game := Campaign.new()
	game.start("Ranger")
	var path := "res://.godot/story_build_%d.json" % Time.get_ticks_usec()
	for field in ["mission","side_wins"]:
		var incomplete := game.data.duplicate(true)
		incomplete.erase(field)
		t.check(not game.valid(incomplete),"missing Story field " + field)
	t.check(Campaign.Store.write(path,game.data) and game.load_slot(path),"current Story loadout")
	var hero: Dictionary = game.data.heroes.Hero
	game.change_equipment("Hero","secondary","Warrior")
	t.check(game.adjust_attribute("Hero","Strength",1),"immediate secondary ranks")
	for skill in ["interrupt","venom_dart","quick_strike"]:
		if skill not in game.data.learned: game.data.learned.append(skill)
	t.check(game.place_skill("Hero","interrupt",0),"equip bow skill")
	game.toggle("Hero","interrupt",true)
	game.place_skill("Hero","venom_dart",1)
	game.toggle("Hero","venom_dart",true)
	game.place_skill("Hero","venom_dart",0)
	t.check(hero.bar[0]=="venom_dart" and "venom_dart" in hero.manual,"reorder keeps mode")
	var notice := game.change_equipment("Hero","weapon","Two-handed sword")
	t.check(notice.contains("Disrupting Shot") and "interrupt" not in hero.bar and "interrupt" not in hero.manual,"remove incompatible skill and flag")
	t.check(not game.place_skill("Hero","interrupt",0) and "interrupt" in game.data.learned,"shared unlock retained")
	notice = game.change_equipment("Hero","secondary","Cleric")
	t.check(notice.contains("3 points") and hero.weapon=="Bow" and game.build_for("Hero").remaining()==13,"refund ranks and revert weapon")
	game.change_equipment("Hero","passive","")
	t.check(game.load_slot(path) and not game.recovered and game.data.heroes.Hero.passive=="","empty passive survives reload")
	game.quest()
	game.deploy("road",["Hero"])
	var unit := game.encounter().party[0]
	t.check(not unit.passive and unit.secondary.id=="Cleric" and unit.priorities[0].manual_only,"saved build enters combat")
	game.change_equipment("Hero","secondary","Warrior")
	t.check(not game.place_skill("Hero","quick_strike",0) and game.data.heroes.Hero.secondary=="Cleric","mission locks build")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func _finish_route(game: Campaign) -> void:
	while game.data.site:
		var state := BattleState.new(game.encounter())
		state.outcome = "Victory"
		if not game.resolve(game.data.attempt,state):
			break

func _missions(t) -> void:
	var game := Campaign.new()
	game.start("Ranger")
	game.quest()
	t.check(not game.deploy("road",["Hero"],"missing"),"reject unknown encounter")
	for site in Campaign.Region.SITES:
		var route := Campaign.Region.route(site)
		for key in route.slice(1):
			t.check(not game.deploy(site,["Hero"],key),"cannot enter midway at "+key)
		t.check(game.deploy(site,["Hero"]),"deploy at "+site)
		var index := 0
		var total := Campaign.Region.fight_count(site)
		for key in route:
			var info := Campaign.Region.mission(site,key)
			for i in info.waves.size():
				var snapshot: Dictionary = JSON.parse_string(JSON.stringify(game.data))
				t.check(game.valid(snapshot) and snapshot.mission == key and snapshot.wave==i,"saved encounter "+key)
				game.data = snapshot
				t.check(game.fight_index()==index,"route counter")
				var state := BattleState.new(game.encounter())
				state.outcome = "Victory"
				var wallet: int = game.data.gold
				game.resolve(game.data.attempt,state)
				index += 1
				t.check(game.data.gold == wallet+info.gold and game.victory.wave==index and game.victory.count==total,"one reward per wave")
			t.check(game.completed(site,key) and game.data.vitals.is_empty(),"stage cleared and recovered")
		t.check(not game.data.site and index==total,"return only at route end")
		if site == "road":
			game.quest()
	t.check(game.deploy("road",["Hero"]) and game.fight_index()==0,"revisit begins at first fight")

func _vault(t) -> void:
	var game := Campaign.new()
	game.start("Warrior")
	game.quest()
	t.check(game.deploy("road",["Hero"],"vault"),"vault opens with road quest")
	t.check(game.current_mission().waves.size()==10,"ten vault encounters")
	for i in 2:
		var state := BattleState.new(game.encounter())
		state.outcome = "Victory" if i==0 else "Defeat"
		game.resolve(game.data.attempt,state)
		if i == 0:
			t.check(game.valid(game.data),"valid Vault checkpoint")
			var invalid := game.data.duplicate(true)
			invalid.vitals.Hero.timers.basic = -1
			t.check(not game.valid(invalid),"Story rejects negative timer")
			invalid = game.data.duplicate(true)
			invalid.vitals.Hero.energy = INF
			t.check(not game.valid(invalid),"Story rejects nonfinite energy")
			invalid = game.data.duplicate(true)
			invalid.vitals.Hero.timers["copy/unknown"] = 2.5
			t.check(not game.valid(invalid),"Story rejects invalid binding")
	t.check(game.data.gold==10 and game.data.heroes.Hero.xp==22 and not game.completed("road","vault"),"vault defeat keeps only earned rewards")
	game._recruit("Mira")
	game._recruit("Rowan")
	t.check(not game.deploy("road",game.data.roster,"vault"),"vault rejects a third hero")
	t.check(game.deploy("road",["Hero","Mira"],"vault") and game.data.wave==0,"retry starts at entrance")
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(game.data))
	t.check(game.valid(snapshot),"resume two heroes in the grasslands")
	snapshot.mission = "patrol"
	t.check(not game.valid(snapshot),"same opening foes cannot bypass solo patrol limit")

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
	var path := "res://.godot/story_version_%d.json" % Time.get_ticks_usec()
	for version in [1,2]:
		var unsupported := game.data.duplicate(true)
		unsupported.version = version
		Campaign.Store.write(path,unsupported,false)
		var loaded := Campaign.new()
		t.check(not loaded.load_slot(path) and loaded.data.is_empty(),"reject unsupported Story version %d" % version)
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))

func _effects(t) -> void:
	var game := Campaign.new()
	game.start("Warrior")
	game.quest()
	game.deploy("road",["Hero"])
	var fight := game.encounter()
	var sim := BattleSimulation.new(fight,t.Passive.new())
	var hero := sim.state.units[0]
	var poison := preload("res://content/statuses/poison.tres")
	var stance := preload("res://content/statuses/berserkers_fury.tres")
	hero.apply_status(stance,0,0,3).instance.skill_id = &"berserkers_fury"
	for damage in [2,3]:
		var stack := hero.apply_status(poison,1,damage,4).instance
		stack.elapsed = 58
		stack.remaining -= 58
	var enemy := sim.state.units[1]
	enemy.apply_status(poison,0,999,2).instance.elapsed = 59
	sim.step()
	t.check(sim.state.outcome=="Victory" and hero.statuses.size()==3,"victory retains live effects")
	var direct := BattleState.new(fight)
	direct.carry_party_from(sim.state)
	t.check(direct.units[0].statuses[0] != hero.statuses[0] and direct.units[0].statuses[0].remaining==179,"independent route effect copy")
	game.resolve(game.data.attempt,sim.state)
	game.data = JSON.parse_string(JSON.stringify(game.data))
	t.check(game.valid(game.data),"stage checkpoint with effects")
	var invalid := game.data.duplicate(true)
	for field in ["binding","source_types","carried_types","trigger_ranks","triggers","paid_through","extension"]:
		var incomplete := game.data.duplicate(true)
		incomplete.statuses.Hero[0].erase(field)
		t.check(not game.valid(incomplete),"reject incomplete status without " + field)
	invalid.statuses.Hero[0].id = "unknown"
	t.check(not game.valid(invalid),"reject unknown checkpoint effect")
	var next := BattleSimulation.new(game.encounter(),t.Passive.new())
	game.prepare(next.state)
	var unit := next.state.units[0]
	t.check(unit.statuses.size()==3 and unit.statuses[0].skill_id==&"berserkers_fury" and unit.statuses[0].remaining==179,"restore stance without refreshing")
	next.step()
	t.check(unit.health==unit.max_health-5 and unit.statuses[1].source_id==-1,"two poison ticks due immediately without crediting new foes")
	unit.apply_status(poison,1,1,2)
	t.check(unit.statuses.back().order==4,"new stack follows restored stacks")
	next.advance(3)
	t.check(not unit.has_status(stance.id) and hero.statuses[0].remaining==179,"expiry respects original duration and prior snapshot")
	_finish_route(game)
	t.check(not game.data.has("statuses"),"village clears route effects")

func run(t) -> bool:
	_scaling_curves(t)
	_build_editor(t)
	_effects(t)
	_vault(t)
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
	_finish_route(game)
	game.quest()
	game.quest()
	game.adjust_attribute("Mira","Devotion",1)
	t.check(game.build_for("Hero").ranks.is_empty(),"same profession has independent ranks")
	t.check(game.data.gold == 107 and game.data.heroes.size() == 2,"quest claimed once")
	t.check(game.buy("quick_strike") and not game.buy("quick_strike"),"unique purchases")
	var wallet: int = game.data.gold
	game.data.gold = 29
	t.check(not game.buy("mark"),"reject unaffordable skill")
	game.data.gold = wallet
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
	_finish_route(game)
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
