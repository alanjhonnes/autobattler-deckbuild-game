extends RefCounted

const World = preload("res://expedition/world.gd")
const Party = preload("res://expedition/party.gd")
const Encounters = preload("res://expedition/encounters.gd")
const Store = preload("res://app/save_store.gd")
const STARTERS := ["Warrior","Cleric","Ranger"]
const STARTER_HEALS := {
	"Warrior": "lions_fortitude", "Ranger": "life_flask",
	"Paladin": "replenishing_strike", "Sorcerer": "arcane_renewal",
}
const CLASSES := ["Warrior","Cleric","Ranger","Paladin","Sorcerer","Warlock"]
const PHASES := ["atlas","fight","reward","camp","victory","defeat","legacy"]
var world := World.new()
var party := Party.new()
var profile: Array = []
var cleared: Array = [0]
var phase := "setup"
var node := -1
var offers: Array = []
var training: Array = []
var message := ""
var guardians := 0
var final_level := 0
var revision := 0
var run_id := ""
var commitment := {}
var path := ""
var blocked := false

var threat: int:
	get: return mini(world.limit,cleared.size()-1)

func start(value: int, count: int, difficulty: int, mods: Array, hero: String, skill := "", secondary := "", weapon := "", priorities := [], passive := "") -> void:
	run_id = "%d-%d" % [Time.get_ticks_usec(),randi()]
	commitment = {}
	world.generate(value,count,difficulty,mods)
	party = starting_party(hero,secondary,weapon,priorities,passive)
	cleared = [0]
	offers = []
	training = []
	guardians = 0
	final_level = 0
	node = -1
	message = ""
	phase = "atlas"
	apply_legacy(party, hero, skill)

func apply_legacy(roster: Party, hero: String, skill: String) -> void:
	if skill in starting_skills(roster,hero):
		var copy := roster.setup.acquire(roster.skills[skill])
		if skill != STARTER_HEALS.get(hero, ""):
			roster.setup.equip(hero,copy)

func starting_secondaries(hero: String) -> Array:
	var options := []
	for school in CLASSES:
		if school != hero and (school in STARTERS or school in profile):
			options.append(school)
	return options

static func _unlocked_schools(unlocks: Array) -> Array:
	if "Cross-training" not in unlocks and "Crown" not in unlocks:
		return []
	return CLASSES.filter(func(id): return id in STARTERS or id in unlocks)

func starting_passives(hero: String) -> Array:
	if hero not in _unlocked_schools(profile): return []
	var choices := [hero]
	for passive in Party.CATALOG.playable()[hero].primary.additional_passives:
		choices.append(String(passive.id))
	return choices

func starting_party(hero: String, secondary := "", weapon := "", priorities := [], passive := "") -> Party:
	var roster := Party.new()
	roster.recruit(hero)
	var setup := roster.setup
	if passive in starting_passives(hero):
		setup.add_starting_passive(hero)
		if passive != hero:
			for copy in setup.passive_options(hero):
				if copy and setup.passive_for_copy(copy).id == passive:
					setup.equip_passive(hero, copy)
					break
	if secondary in starting_secondaries(hero):
		setup.set_secondary(hero, secondary)
	if STARTER_HEALS.has(hero):
		var copy := setup.acquire(roster.skills[STARTER_HEALS[hero]])
		# Keep interrupts and protection ahead of the new heal.
		match hero:
			"Warrior": setup.equip(hero, copy, 0)
			"Ranger":
				setup.equip(hero, &"interrupt", 0)
				setup.equip(hero, copy, 1)
			"Sorcerer": setup.equip(hero, copy, 1)
			"Paladin": setup.equip(hero, copy)
	if weapon:
		setup.set_weapon(hero,weapon)
	if priorities:
		var valid := loadout_options(roster,hero)
		var chosen := []
		for id in priorities:
			if id in valid and id not in chosen and chosen.size()<setup.limit():
				chosen.append(id)
		if chosen:
			for key in setup.bars[hero].duplicate():
				setup.unequip(key)
			for id in chosen:
				if not setup.rules.has(id):
					setup.acquire(roster.skills[id])
				setup.equip(hero,id)
	return roster

func loadout_options(roster: Party, hero: String) -> Array:
	var options := []
	var build := roster.setup.builds[hero]
	for key in roster.skills:
		if key not in profile and not roster.setup.rules.has(key):
			continue
		var skill: SkillDefinition = roster.skills[key].skill
		if not skill.requirement(build.primary,build.secondary,build.equipped):
			options.append(key)
	return options

func starting_skills(roster: Party, hero: String) -> Array:
	var result := []
	var build := roster.setup.builds[hero]
	for key in profile:
		if roster.skills.has(key) and (not roster.setup.rules.has(key) or key == STARTER_HEALS.get(hero, "")):
			var spell: SkillDefinition = roster.skills[key].skill
			if not spell.requirement(build.primary,build.secondary,build.equipped):
				result.append(key)
	return result

func _starter_unlocks() -> Array:
	# Only offer skills that change a currently available starting loadout.
	var result := []
	var templates := Party.CATALOG.playable()
	for hero in CLASSES:
		if hero not in STARTERS and hero not in profile:
			continue
		var template: CombatantDefinition = templates[hero]
		var defaults := []
		for rule in template.priorities:
			defaults.append(String(rule.skill.id))
		for key in party.skills:
			if key in defaults or key in profile or key in result:
				continue
			var spell: SkillDefinition = party.skills[key].skill
			if not spell.requirement(template.primary,null,template.primary.default_weapon):
				result.append(key)
	return result

func available(id: int) -> bool:
	if phase != "atlas" or id <= 0 or id > world.boss:
		return false
	if threat == world.limit:
		return id == world.boss
	return world.distance(id,cleared) == 1

func battle(id: int) -> EncounterDefinition:
	var encounter := Encounters.make(world,party,id,threat)
	encounter.id = StringName("%s/%d" % [run_id,id])
	return encounter

func combat_route(id: int) -> Array[EncounterDefinition]:
	var legacy_finale: bool = phase == "fight" and id == node and commitment.get("legacy_finale",false)
	return Encounters.route(world,party,id,threat,"%s/%d" % [run_id,id],legacy_finale)

static func _formation(fight: EncounterDefinition) -> Dictionary:
	var enemies := []
	for unit in fight.enemies:
		var actions := []
		for rule in unit.priorities:
			actions.append(String(rule.skill.id))
		enemies.append([String(unit.id),unit.title,unit.max_health,unit.attack,unit.attack_speed,
			String(unit.basic_attack.id),actions])
	return {"enemies":enemies, "scout":Encounters.scout(fight)}

static func _lock(identity: String, map: World, roster: Party, target: int, spent: int, rewards: Array, legacy := false, legacy_finale := false) -> Dictionary:
	var encounter_id := "%s/%d" % [identity,target]
	var locked := {"id":encounter_id, "tier":map.tier(spent), "local":map.corrupted(target,spent),
		"arena":Encounters.arena(map,target), "rewards":rewards}
	if legacy:
		locked.merge(_formation(Encounters.make(map,roster,target,spent,-1,true)))
	else:
		var fights := Encounters.route(map,roster,target,spent,encounter_id,legacy_finale)
		locked.merge(_formation(fights.back()))
		var approach := {}
		for index in range(fights.size()-1):
			var fight := fights[index]
			approach[String(fight.id)] = _formation(fight)
		locked["approach"] = approach
		if legacy_finale:
			locked["legacy_finale"] = true
	# Normalize nested integer fields to the numeric type used by JSON saves.
	return JSON.parse_string(JSON.stringify(locked,"",true,not legacy))

func discover(id: String) -> bool:
	if id in profile or not party.skills.has(id):
		return false
	profile.append(id)
	return true

func unlock(key: String) -> void:
	if not key in profile:
		profile.append(key)

func bonus() -> int:
	return world.mods.size() - int(3 in world.mods and guardians == 0)

func event_text(id: int) -> String:
	match world.sites[id].region:
		0: return "A healer guards a grove of thorns. Rest, invite a traveler or brave the thorns for experience."
		1: return "A caravan shelters from falling ash. Take refuge or help salvage a burning wagon."
		_: return "A scholar has opened a sealed archive. Their forbidden lesson comes at a price."
	return ""

func choices(id: int) -> Array:
	var pool: Array = []
	var site := world.sites[id]
	var rng := world.stream("loot/%d" % id)
	var count := 2 + bonus()
	var recruit: bool = site.kind in ["Recruitment","Event","Boss"] or (site.kind == "Battle" and rng.randf() < 0.28)
	if id == world.boss:
		for hero in CLASSES.slice(3):
			if hero not in profile:
				pool.append("Unlock " + hero)
		for key in _starter_unlocks():
			pool.append("Learn " + key)
		if pool.is_empty():
			return ["Complete"]
	elif site.kind == "Recruitment":
		for hero in CLASSES:
			pool.append("Recruit " + hero)
		count = 3
	elif site.kind != "Camp":
		var result: Array = []
		if recruit:
			result.append("Recruit " + CLASSES[rng.randi_range(0,CLASSES.size()-1)])
		if site.kind in ["Treasure","Event","Boss"]:
			var schools := CLASSES.duplicate()
			for name in training:
				schools.erase(name)
			if schools:
				result.append("Train " + schools[rng.randi_range(0,schools.size()-1)])
		if site.kind == "Event":
			result.append("Recover")
			result.append("Risk")
			if "Crown" in profile:
				result.append("Sanctum")
		if site.kind == "Treasure" and "Rescuer" in profile:
			result.append("Recruit " + CLASSES[rng.randi_range(0,CLASSES.size()-1)])
		if site.kind in ["Elite","Boss"]:
			count += 1
		if world.corrupted(id,threat):
			count += 1
		var theme: Array = Encounters.THEMES[site.region]
		result.append("Take " + theme[rng.randi_range(0,theme.size()-1)])
		for key in party.skills:
			if ("Take "+key) not in result:
				pool.append("Take " + key)
		while not pool.is_empty() and count > 1:
			result.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
			count -= 1
		return result
	var selected := []
	while pool and selected.size() < count:
		selected.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))
	return selected

func describe(option: String) -> String:
	var parts := option.split(" ")
	match parts[0]:
		"Learn": return "Unlock skill  ·  " + party.skills[parts[1]].skill.title
		"Take": return "Skill  ·  " + party.skills[parts[1]].skill.title
		"Train": return "Training + weapon  ·  " + parts[1]
		"Recover": return "Restore the roster"
		"Risk": return "Gain 100 XP  ·  active heroes lose 40% HP"
		"Sanctum": return "Hidden refuge  ·  camp and swap"
		"Unlock": return "New starter  ·  " + parts[1]
	return option

func commit(id: int, expected := -1) -> bool:
	if (expected >= 0 and expected != revision) or not available(id):
		return false
	node = id
	offers = choices(id)
	message = ""
	match world.sites[id].kind:
		"Battle","Elite","Boss":
			phase = "fight"
			commitment = _lock(run_id,world,party,node,threat,offers)
		"Camp":
			party.rest()
			phase = "camp"
			cleared.append(node)
		_:
			phase = "reward"
			cleared.append(node)
	return true

func resolve(state: BattleState) -> bool:
	if phase != "fight" or not state.outcome:
		return false
	var finale: bool = String(state.encounter_id) == commitment.id
	var lost_approach: bool = state.outcome == "Defeat" and commitment.approach.has(String(state.encounter_id))
	if not finale and not lost_approach:
		return false
	commitment = {}
	if state.outcome != "Victory":
		phase = "defeat"
		final_level = party.setup.level
		training.clear()
		offers.clear()
		return true
	var kind: String = world.sites[node].kind
	var xp := 100 if kind == "Battle" else 150 if kind == "Elite" else 200
	party.victory(state,xp)
	message = "Victory   +%d XP" % xp
	if (kind == "Boss" or node == world.boss) and guardians == 0:
		var starter := party.professions[0]
		if party.setup.grant_passive(starter):
			var passive := party.setup.builds[starter].primary.passive
			message += "\n%s earned %s. %s" % [starter, passive.title, passive.describe()]
	if node == world.boss:
		phase = "legacy"
		unlock("Crown")
		# A first use during the final fight can earn one of the locked options.
		# Keep the other rolls and fill only newly redundant slots.
		var width := offers.size()
		for option in offers.duplicate():
			if option.begins_with("Learn ") and option.trim_prefix("Learn ") in profile:
				offers.erase(option)
		if offers.size() < width:
			for option in choices(node):
				if option not in offers and offers.size() < width:
					offers.append(option)
		cleared.append(node)
		return true
	if kind == "Boss":
		guardians += 1
		unlock("Cross-training")
		message += "   ·   Cross-training unlocked"
	cleared.append(node)
	phase = "reward"
	return true

func claim(option: String, expected := -1) -> bool:
	if (expected >= 0 and expected != revision) or phase not in ["reward","legacy"] or option not in offers:
		return false
	var parts := option.split(" ")
	match parts[0]:
		"Recruit":
			party.recruit(parts[1])
			if world.sites[node].kind == "Battle":
				unlock("Rescuer")
		"Train":
			training.append(parts[1])
		"Take":
			party.setup.acquire(party.skills[parts[1]])
		"Unlock","Learn":
			unlock(parts[1])
		"Recover","Sanctum":
			party.rest()
		"Risk":
			party.risk_lesson()
	message = describe(option)
	phase = "victory" if phase == "legacy" else "atlas"
	if phase == "victory":
		final_level = party.setup.level
		training.clear()
	if option == "Sanctum":
		phase = "camp"
	offers.clear()
	return true

func snapshot() -> Dictionary:
	return {"version":World.VERSION,"revision":revision,"seed":world.world_seed,
		"run_id":run_id,"commitment":commitment,
		"layout":world.layout(),
		"size":world.boss,"difficulty":world.difficulty,"mods":world.mods,
		"phase":phase,"node":node,"profile":profile,"cleared":cleared,
		"party":null if final_level else party.serialize(),"final_level":final_level,
		"training":training,"offers":offers,
		"guardians":guardians,"message":message,"limit":world.limit}

func save() -> bool:
	revision += 1
	if path.is_empty():
		return true
	var data := snapshot()
	# Prove the staged payload can be reopened before replacing either copy.
	var reader = get_script().new()
	if not reader.restore(JSON.parse_string(JSON.stringify(data,"",true,true))):
		return false
	# Each file is independently staged and replaced. Never rotate a damaged
	# primary over the only valid backup while recovering from a failed write.
	for file in [path,path+".bak"]:
		if not Store.write(file,data,false) or Store.read(file).get("revision") != revision:
			return false
	return true

func load_slot(file: String) -> void:
	path = file
	if path.is_empty():
		return
	for suffix in ["",".bak"]:
		if not FileAccess.file_exists(file+suffix):
			continue
		blocked = true
		var data := Store.read(file+suffix)
		if data.has("version") and data.version != World.VERSION:
			return
		if restore(data):
			blocked = false
			return
		if data.get("phase") in ["defeat","victory","legacy"]:
			# Never fall back to a live battle after a recorded terminal result.
			var backup := Store.read(file+".bak")
			if backup.get("phase") == data.phase and backup.get("revision") == data.get("revision"):
				blocked = not restore(backup)
			return

func restore(data: Dictionary) -> bool:
	if data.get("version") != World.VERSION or data.get("phase") not in PHASES:
		return false
	for key in ["mods","cleared","offers","profile","training","layout"]:
		if not data.get(key) is Array:
			return false
	for key in ["size","seed","difficulty","node","revision","guardians","limit"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or data[key] != int(data[key]):
			return false
	if data.revision < 0 or data.size < 24 or data.size > 40 or int(data.difficulty) not in [0,1,2]:
		return false
	var flags := []
	for flag in data.mods:
		if typeof(flag) not in [TYPE_FLOAT,TYPE_INT] or int(flag) != flag or int(flag) not in [0,1,2,3,4] or int(flag) in flags:
			return false
		flags.append(int(flag))
	var map := World.new()
	map.generate(int(data.seed),int(data.size),int(data.difficulty),flags)
	if not map.matches_layout(data.layout) or map.limit != data.limit or data.node < -1 or data.node > map.boss:
		return false
	var visited := []
	var guardian_count := 0
	for entry in data.cleared:
		if typeof(entry) not in [TYPE_FLOAT,TYPE_INT] or entry != int(entry) or entry < 0 or entry > map.boss or int(entry) in visited:
			return false
		var id := int(entry)
		if visited.size()>map.limit:
			if id != map.boss:
				return false
		elif visited and map.distance(id,visited) != 1:
			return false
		if map.boss in visited:
			return false
		if id != map.boss and map.sites[id].kind == "Boss":
			guardian_count += 1
		visited.append(int(entry))
	if not visited or visited[0] != 0 or guardian_count != data.guardians:
		return false
	if (map.boss in visited) != (data.phase in ["legacy","victory"]):
		return false
	if data.phase in ["fight","defeat"]:
		var target := int(data.node)
		if target < 1 or map.sites[target].kind not in ["Battle","Elite","Boss"]:
			return false
		if visited.size()>map.limit:
			if target!=map.boss:
				return false
		elif map.distance(target,visited)!=1:
			return false
	elif data.node != (-1 if visited.size()==1 else visited.back()):
		return false
	var candidate := Party.new()
	var finished: bool = data.phase in ["victory","defeat"]
	var summary = data.get("final_level",0)
	if typeof(summary) not in [TYPE_INT,TYPE_FLOAT] or int(summary) != summary:
		return false
	if finished and data.has("final_level"):
		if summary < 1 or summary > Party.Setup.TABLE.max_level or data.get("party") != null or data.training:
			return false
	elif summary != 0 or not data.get("party") is Dictionary or not candidate.restore(data.party, guardian_count > 0 or map.boss in visited,_unlocked_schools(data.profile)):
		return false
	elif finished:
		summary = candidate.setup.level
	for key in data.training:
		if key not in CLASSES:
			return false
	for key in data.profile:
		if not key is String or (key not in CLASSES and key not in candidate.skills and key not in ["Crown","Cross-training","Rescuer"]):
			return false
	var kind: String = map.sites[int(data.node)].kind if data.node > 0 else ""
	if data.phase == "camp" and kind != "Camp" and not (kind == "Event" and "Crown" in data.profile):
		return false
	if data.phase == "reward" and kind == "Camp":
		return false
	if (data.phase in ["fight","reward","legacy"]) == data.offers.is_empty():
		return false
	var seen := {}
	for option in data.offers:
		if not option is String:
			return false
		if seen.has(option):
			return false
		seen[option] = true
		var pair: PackedStringArray = option.split(" ")
		if (data.node == map.boss) != (pair[0] in ["Unlock","Learn","Complete"]):
			return false
		if option == "Complete" and data.offers.size() == 1:
			continue
		if option in ["Recover","Risk","Sanctum"] and kind == "Event":
			continue
		if kind == "Recruitment" and pair[0] != "Recruit":
			return false
		if pair.size() != 2 or pair[0] not in ["Recruit","Take","Unlock","Learn","Train"]:
			return false
		if pair[0] in ["Take","Learn"]:
			if not candidate.skills.has(pair[1]):
				return false
		elif pair[1] not in CLASSES:
			return false
	if data.phase in ["fight","reward","legacy","camp"] and data.node < 1:
		return false
	if data.phase in ["fight","defeat"] and int(data.node) in visited:
		return false
	if data.phase in ["reward","camp","legacy"] and int(data.node) not in visited:
		return false
	var identity = data.get("run_id","legacy-%d" % int(data.seed))
	if not identity is String or identity.is_empty():
		return false
	var locked := {}
	var saved_lock = data.get("commitment")
	if data.phase == "fight":
		var legacy_finale: bool = saved_lock is Dictionary and saved_lock.get("legacy_finale") == true and kind == "Elite"
		# The previous save format locked only the finale. Keep that result
		# and derive the approach from the same seed when resuming.
		var migrating := false
		if saved_lock is Dictionary and not saved_lock.has("approach"):
			migrating = saved_lock == _lock(identity,map,candidate,int(data.node),visited.size()-1,data.offers,true)
			legacy_finale = migrating and kind == "Elite"
		locked = _lock(identity,map,candidate,int(data.node),visited.size()-1,data.offers,false,legacy_finale)
		if migrating:
			saved_lock = locked
		elif saved_lock is Dictionary and saved_lock.get("approach") is Dictionary:
			# Previous routes had one fewer approach fight. Check the entire
			# old lock before adding the new fight immediately before the finale.
			var shorter := locked.duplicate(true)
			shorter.approach.erase("%s/%d" % [locked.id,locked.approach.size()])
			if saved_lock == shorter:
				saved_lock = locked
	if data.has("run_id") and saved_lock != locked:
		return false
	run_id = identity
	final_level = int(summary)
	commitment = locked
	world = map
	party = candidate
	node = int(data.node)
	cleared = visited
	training = [] if finished else data.training
	revision = int(data.revision)
	phase = data.phase
	profile = data.profile
	message = str(data.get("message",""))
	offers = data.offers
	guardians = int(data.guardians)
	return true
