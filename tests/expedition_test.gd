extends RefCounted
const Run = preload("res://expedition/run.gd")

func run(t) -> bool:
	var game := Run.new()
	for mask in 32:
		var flags := []
		for bit in 5:
			if mask & (1<<bit):
				flags.append(bit)
		for mode in 3:
			for count in range(24,41):
				game.start(1000*mask + 100*mode + count,count,mode,flags,"Warrior")
				var map := game.world
				var regions := {}
				var reached := [0]
				var recruit := false
				for step in range(3):
					var frontier := []
					for i in range(1,count):
						if map.sites[i].kind == "Boss":
							regions[map.sites[i].region] = true
						elif map.distance(i,reached) == 1:
							frontier.append(i)
							if step < 3 and map.sites[i].kind == "Recruitment":
								recruit = true
					reached.append_array(frontier)
				t.check(map.distance(count,reached)==1 and map.limit>3,"direct route %d" % map.world_seed)
				t.check(recruit and regions.size()==3,"regions and recruit %d" % map.world_seed)
	game.start(17,32,0,[0,2],"Warrior")
	t.check(game.commit(1),"commit first battle")
	var other := Run.new()
	t.check(other.restore(JSON.parse_string(JSON.stringify(game.snapshot()))),"reload committed battle")
	var fight := other.battle(1)
	var state := BattleState.new(fight)
	state.outcome = "Victory"
	state.units[0].health = 0
	t.check(other.resolve(state) and not other.resolve(state),"single resolution")
	t.check(other.party.vitals.Warrior[0]==46 and other.threat==1,"revival and level")
	t.check(other.claim(other.offers[0]) and not other.claim("Recover"),"claim once")
	for hero in Run.CLASSES:
		other.party.recruit(hero)
	var restored := Run.new()
	t.check(restored.restore(JSON.parse_string(JSON.stringify(other.snapshot()))),"full roster reload")
	t.check(restored.party.fallen == ["Warrior"],"revival survives rewards, recruitment and reload")
	t.check(restored.party.active.size()==3 and restored.party.setup.formation.size()==7,"unlimited reserves")
	var setup := restored.party.setup
	var invalid := restored.party.serialize().duplicate(true)
	invalid.timers["basic/Warrior"] = -1
	t.check(not restored.party.restore(invalid) and restored.party.setup == setup,"bad timer leaves Expedition roster intact")
	invalid = restored.party.serialize().duplicate(true)
	invalid.hp.Warrior[1] = NAN
	t.check(not restored.party.restore(invalid),"Expedition rejects nonfinite energy")
	var source: String = setup.formation[1]
	var copy: StringName = setup.bars[source][0]
	restored.party.timers["copy/"+String(copy)] = 7.5
	t.check(setup.equip("Warrior",copy) and copy not in setup.bars[source],"move copy from roster")
	var fresh := BattleState.new(restored.battle(1))
	restored.party.apply(fresh)
	t.check(fresh.units[0].loadout.slots[setup.bars.Warrior.find(copy)].work_remaining == 7.5,"transfer keeps cooldown")
	_test_nodes(t)
	_test_ending(t)
	_test_save(t)
	_test_previews(t)
	_test_reload_route(t)
	_test_unlocks(t)
	_test_guards(t)
	_test_combat_routes(t)
	game.start(769,32,0,[],"Warrior")
	game.world.sites[1].kind = "Event"
	game.commit(1)
	t.check(game.claim("Risk") and game.threat==1 and game.party.setup.level==2,"event trades health for XP")
	t.check(game.party.vitals.Warrior[0]==138,"event cost after leveling")
	return true

func _test_combat_routes(t) -> void:
	var game := Run.new()
	game.start(561,32,1,[3],"Warrior")
	var checked := {}
	for id in range(1,game.world.sites.size()):
		var kind: String = game.world.sites[id].kind
		if kind not in ["Battle","Elite","Boss"]:
			continue
		var role := "Heart" if id == game.world.boss else kind
		if checked.has(role):
			continue
		checked[role] = true
		var route := game.combat_route(id)
		t.check(route.size()==(3 if kind=="Battle" else 4 if kind=="Elite" else 5),"fight count "+role)
		var previous_health := 0
		for index in route.size():
			var encounter := route[index]
			var health := 0
			for enemy in encounter.enemies:
				health += CombatantState.Stats.new(enemy).max_health
				if index < route.size()-1:
					t.check(enemy.id!=Run.Encounters.WARDEN.id and not enemy.title.ends_with(" Elite"),"leader only in finale "+role)
			t.check(health>previous_health,"enemy health increases at fight %d of %s" % [index+1,role])
			previous_health = health
		if role == "Elite":
			t.check(route.back().enemies[0].title.ends_with(" Elite"),"named elite finale")
			var elite: CombatantDefinition = route.back().enemies[0]
			var escort: CombatantDefinition = route.back().enemies[1]
			t.check(elite.max_health>escort.max_health and elite.priorities.size()>escort.priorities.size(),"elite is stronger than its escort")
		elif kind == "Boss":
			t.check(route.back().enemies[0].id==Run.Encounters.WARDEN.id,"boss finale "+role)
	t.check(checked.size()==4,"all combat node types tested")
	game.commit(1)
	var route := game.combat_route(1)
	var first := BattleState.new(route[0])
	first.outcome = "Victory"
	t.check(not game.resolve(first) and game.threat==0 and game.party.xp==0,"approach victory does not resolve node")
	var loaded := _reload(t,game)
	t.check(loaded.combat_route(1)[0].id==route[0].id and loaded.commitment==game.commitment,"all fights locked on reload")
	var prior_save := game.snapshot()
	prior_save.commitment = game.commitment.duplicate(true)
	prior_save.commitment.approach.erase("%s/2" % game.commitment.id)
	t.check(loaded.restore(JSON.parse_string(JSON.stringify(prior_save))) and loaded.commitment==game.commitment,"add a fight to the previous committed route")
	prior_save.commitment = Run._lock(game.run_id,game.world,game.party,1,0,game.offers,true)
	t.check(loaded.restore(JSON.parse_string(JSON.stringify(prior_save))) and loaded.commitment==game.commitment,"migrate a committed single encounter")
	first.outcome = "Defeat"
	t.check(game.resolve(first) and game.phase=="defeat" and game.threat==0 and game.offers.is_empty(),"defeat during approach ends Expedition")

	for seed_id in range(1,20):
		game.start(seed_id,32,0,[1],"Warrior")
		# Node 1 is a guaranteed opening battle connected to the sanctuary.
		game.cleared = [0,1]
		for id in game.world.sites[1].links:
			if game.world.sites[id].kind == "Elite" and game.commit(id):
				var old_elite := Run._lock(game.run_id,game.world,game.party,id,game.threat,game.offers,true)
				var saved := game.snapshot()
				saved.commitment = old_elite
				var migrated := loaded.restore(JSON.parse_string(JSON.stringify(saved)))
				t.check(migrated,"migrate a committed elite")
				if migrated:
					t.check(loaded.commitment.enemies==old_elite.enemies and loaded.combat_route(id).size()==4,"preserve the committed elite formation")
					_reload(t,loaded)
				return
	t.check(false,"expected a reachable elite in the seed sample")

func _test_previews(t) -> void:
	var game := Run.new()
	game.start(561,32,2,[3],"Cleric")
	var warden := Run.Encounters.WARDEN
	var original := warden.basic_attack.effects[0].describe()
	for id in range(1,33):
		if game.world.sites[id].kind not in ["Battle","Boss","Elite"]:
			continue
		var first := Run.Encounters.scout(game.battle(id))
		var second := Run.Encounters.scout(game.battle(id))
		t.check(first==second,"stable scouting %d" % id)
	t.check(warden.basic_attack.effects[0].describe()==original,"preview leaves Adventure unchanged")
	var data := JSON.parse_string(JSON.stringify(game.snapshot())) as Dictionary
	data.layout[1][0] = "Treasure"
	t.check(not game.restore(data) and game.world.sites[1].kind=="Battle","reject changed route")

func _test_nodes(t) -> void:
	var game := Run.new()
	for kind in ["Battle","Elite","Recruitment","Camp","Event","Treasure","Boss"]:
		game.start(530,24,1,[0,1,2,3,4],"Cleric")
		game.world.sites[1].kind = kind
		game.world.sites[1].arrival = 0.0
		var combat: bool = kind in ["Battle","Elite","Boss"]
		t.check(game.world.corrupted(1,1)==combat,"corruption eligibility "+kind)
		var options := game.choices(1)
		t.check(game.commit(1) and not game.commit(1),"commit once "+kind)
		if combat:
			var fight := game.battle(1)
			var state := BattleState.new(fight)
			state.outcome = "Victory"
			game.resolve(state)
		if kind == "Boss":
			t.check(game.party.setup.passive_slots.has("Cleric") and game.message.contains("Cleric's Blessing"), "first guardian awards starter passive")
		t.check(game.threat==1 and game.offers==options,"one point and same offers "+kind)
		if kind == "Camp":
			t.check(game.phase=="camp","camp visit")
		else:
			t.check(game.claim(options[0]),"claim "+kind)
			if kind in ["Boss","Event","Recruitment"]:
				t.check(game.party.active.size()==2,"recruit "+kind)
	game.start(414,32,0,[],"Ranger")
	for i in range(1,game.world.boss):
		if game.world.sites[i].kind=="Battle" and game.choices(i)[0].begins_with("Recruit"):
			game.cleared.append(game.world.sites[i].links[0])
			game.commit(i)
			var state := BattleState.new(game.battle(i))
			state.outcome = "Victory"
			game.resolve(state)
			game.claim(game.offers[0])
			break
	t.check("Rescuer" in game.profile,"battle rescue")

func _test_ending(t) -> void:
	var game := Run.new()
	game.start(48,24,2,[0],"Warrior")
	game.cleared = range(game.world.limit+1)
	t.check(game.threat==game.world.limit and game.world.tier(game.threat)==4,"last threshold")
	t.check(not game.available(16) and game.available(24),"only final boss at cap")
	t.check(not game.world.corrupted(24,game.threat),"final boss no local effect")
	game.commit(24)
	var state := BattleState.new(game.battle(24))
	state.outcome = "Victory"
	game.resolve(state)
	t.check(game.phase=="legacy" and game.offers.size()==3,"victory bonus choices")
	var offer: String = game.offers[0]
	t.check(game.claim(offer) and not game.claim(offer) and game.phase=="victory","victory paid once")
	game.start(11,24,0,[],"Ranger")
	t.check("Crown" in game.profile and game.party.xp==0 and game.party.active==["Ranger"],"profile outlives run")

func _test_save(t) -> void:
	var game := Run.new()
	game.start(78,32,1,[],"Cleric")
	game.path = "res://.godot/atlas_test_%d" % Time.get_ticks_usec()
	game.commit(1)
	t.check(game.save(),"commit before battle")
	game.discover("heal")
	var state := BattleState.new(game.battle(1))
	state.outcome = "Defeat"
	game.resolve(state)
	t.check(game.save(),"save defeat")
	var broken := FileAccess.open(game.path,FileAccess.WRITE)
	broken.store_string("{}")
	broken.close()
	var loaded := Run.new()
	loaded.load_slot(game.path)
	t.check(loaded.phase=="defeat" and "heal" in loaded.profile,"backup never revives defeated party")

func _reload(t, game: Run) -> Run:
	var copy := Run.new()
	var data := JSON.parse_string(JSON.stringify(game.snapshot())) as Dictionary
	t.check(copy.restore(data),"restore %s at %d seed %d" % [game.phase,game.node,game.world.world_seed])
	t.check(copy.offers == game.offers and copy.threat == game.threat,"same reward and cost")
	return copy

func _test_reload_route(t) -> void:
	var game := Run.new()
	game.start(561,32,0,[3],"Warrior")
	var map := game.world
	for k in range(1,5):
		var threshold := ceili(map.limit*k/4.0)
		t.check(map.tier(threshold-1)==k-1 and map.tier(threshold)==k,"quarter %d" % k)
	t.check(map.distance(2,[0])==2 and not game.available(2),"type only at distance two")
	for id in [1,2,8,16,24,25,26,27,28,32]:
		var before := game.threat
		var preview := game.choices(id)
		t.check(game.commit(id),"route %d" % id)
		game = _reload(t,game)
		if game.phase == "fight":
			var result := BattleState.new(game.battle(id))
			result.outcome = "Victory"
			t.check(game.resolve(result),"resolve %d" % id)
			game = _reload(t,game)
		t.check(game.offers==preview and game.threat==before+1,"locked offer %d" % id)
		if game.phase=="camp":
			game.phase = "atlas"
		else:
			var offer: String = "Risk" if id==26 else game.offers[0]
			t.check(game.claim(offer),"pending claim %d" % id)
		if id == 1:
			t.check(game.available(2) and game.available(8),"new branch and old frontier")
		if id in [24,25,26,27,28]:
			t.check(game.available(32),"detours keep boss available")
		game = _reload(t,game)
	t.check(game.phase=="victory" and game.guardians==0,"guardian-free victory")
	game.start(561,24,2,[0],"Ranger")
	while game.threat < game.world.limit:
		var next := -1
		for id in range(1,24):
			if game.available(id):
				next = id
				break
		if not game.commit(next):
			t.check(false,"frontier at %d" % game.threat)
			return
		if game.phase=="fight":
			var result := BattleState.new(game.battle(next))
			result.outcome = "Victory"
			game.resolve(result)
		if game.phase=="camp":
			game.phase = "atlas"
		else:
			game.claim(game.offers[0])
	game = _reload(t,game)
	t.check(game.world.distance(24,game.cleared)>1 and game.available(24),"forced confrontation from rim")
	t.check(game.commit(24),"forced boss commit")
	game = _reload(t,game)
	t.check(game.phase=="fight" and game.commitment.tier==4,"cataclysm lock")

func _test_unlocks(t) -> void:
	var game := Run.new()
	game.start(11,32,0,[],"Warrior")
	var original := game.party.setup.snapshot().party[0]
	for key in game._starter_unlocks():
		var usable := false
		game.unlock(key)
		for hero in Run.STARTERS:
			var roster := Run.Party.new()
			roster.recruit(hero)
			if key in game.starting_skills(roster,hero):
				usable = true
		t.check(usable,"available starting skill "+key)
	game.start(11,32,0,[],"Warrior","sweep")
	var current := game.party.setup.snapshot().party[0]
	t.check(game.party.setup.owner("sweep")=="Warrior" and original.max_health==current.max_health and original.max_energy==current.max_energy,"horizontal skill unlock")
	for key in Run.CLASSES:
		game.unlock(key)
	for key in game.party.skills:
		game.unlock(key)
	t.check(game.choices(32)==["Complete"],"exhausted rewards")
	game.start(561,32,0,[3],"Warrior")
	t.check(game.bonus()==0,"no credit for skipping Ancient Power")
	for id in range(1,32):
		if game.world.sites[id].kind=="Boss":
			game.cleared.append(game.world.sites[id].links[0])
			game.commit(id)
			var result := BattleState.new(game.battle(id))
			result.outcome = "Victory"
			game.resolve(result)
			t.check(game.bonus()==1 and "Cross-training" in game.profile,"guardian milestone and credit")
			break

func _test_guards(t) -> void:
	var game := Run.new()
	game.start(561,32,0,[],"Warrior")
	game.commit(1)
	var stale := BattleState.new(game.battle(1))
	stale.outcome = "Victory"
	game.start(561,32,0,[],"Warrior")
	game.save()
	t.check(not game.commit(1,game.revision-1) and game.commit(1,game.revision),"stale preview")
	t.check(not game.resolve(stale),"reject other run result for identical seed")
	var data := game.snapshot().duplicate(true)
	data.commitment.enemies[0][2] += 1
	t.check(not game.restore(data),"reject changed fight")
	game.party.recruit("Cleric")
	game.party.recruit("Ranger")
	game.party.recruit("Paladin")
	game.party.xp = 1900
	game.party.setup.set_level(20)
	game.party.vitals.Paladin = [1,12,2]
	var winner := BattleState.new(game.battle(1))
	winner.units[0].health = 1
	winner.units[1].health = 320
	winner.outcome = "Victory"
	game.resolve(winner)
	var maximum := game.party.setup.builds.Paladin.configure(game.party.setup.roster.Paladin).max_health
	t.check(game.party.vitals.Paladin == [ceili(maximum*0.2),12,2],"reserve health floor at cap")
	t.check(game.party.vitals.Cleric[0]==320 and game.party.vitals.Warrior[0]==190,"survivor health at cap")
	t.check(not game.claim(game.offers[0],game.revision-1),"stale reward request")
