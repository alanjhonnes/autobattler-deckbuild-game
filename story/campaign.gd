extends RefCounted

const Region = preload("res://content/story/greenvale.gd")
const Progression = preload("res://story/progression.gd")
const SAVE_VERSION := 3
const ACTIVE_SLOTS := 8
const CHEAT_GOLD := 1000
const Setup = preload("res://party/party_setup.gd")
const Store = preload("res://app/save_store.gd")
const HERO := "Hero"
var path := ""
var data := {}
var rules := {}
var templates := Setup.CATALOG.playable()
var dirty := false
var recovered := false
## Presentation reads only this completed result, never reapplies rewards.
var victory := {}

func _init() -> void:
	rules[String(Progression.MASTER_RULE.skill.id)] = Progression.MASTER_RULE
	for rule in Setup.CATALOG.collectibles:
		rules[String(rule.skill.id)] = rule
	for unit in templates.values():
		for rule in unit.priorities:
			rules.get_or_add(String(rule.skill.id),rule)

func save() -> bool:
	dirty = not Store.write(path,data,not recovered)
	if not dirty:
		recovered = false
	return not dirty

func load_slot(file: String) -> bool:
	path = file
	if file.is_empty():
		return true
	for suffix in ["",".bak"]:
		var candidate := Store.read(file+suffix)
		if valid(candidate):
			data = candidate
			recovered = not suffix.is_empty()
			return true
	return not FileAccess.file_exists(file) and not FileAccess.file_exists(file+".bak")

func start(job: String) -> void:
	if data or job not in Region.STARTERS:
		return
	data = {"version":SAVE_VERSION,"heroes":{},"roster":[],"learned":[],"gold":0,"active":[],"site":"",
		"attempt":0,"wave":0,"group":[],"vitals":{},"quests":[],"cleared":[],"mission":"main","side_wins":[],
		"message":"Speak to the road warden before leaving Greenvale."}
	_join(HERO,job,1)
	save()

func _join(id: String, job: String, initial: int) -> void:
	data.roster.append(id)
	var bar := []
	for rule in templates[job].priorities:
		var key := String(rule.skill.id)
		if key not in data.learned:
			data.learned.append(key)
		bar.append(key)
	data.heroes[id] = {"job":job,"xp":Progression.start_xp(initial),"bar":bar,"manual":[],"attributes":{}}
	_default_loadout(data.heroes[id])

func _default_loadout(hero: Dictionary) -> void:
	var primary: ProfessionDefinition = templates[hero.job].primary
	hero.secondary = ""
	hero.weapon = String(primary.default_weapon.id)
	hero.passive = String(primary.passive.id)

func level(id: String) -> int:
	return Progression.level(data.heroes[id].xp)

func _build_for(hero: Dictionary) -> Setup.Build:
	var build := Setup.Build.new(templates[hero.job].primary)
	build.level = Progression.level(hero.xp)
	if not build.restore(hero):
		return null
	return build

func build_for(id: String) -> Setup.Build:
	return _build_for(data.heroes[id])

func adjust_attribute(id: String, key: String, step: int) -> bool:
	if dirty or data.site or id not in data.heroes:
		return false
	var build := build_for(id)
	if not build.adjust(key,step):
		return false
	data.heroes[id].attributes = build.ranks
	save()
	return true

func eligible(build: Setup.Build, key: String) -> bool:
	return rules.has(key) and rules[key].skill.requirement(build.primary,build.secondary,build.equipped).is_empty()

func change_equipment(id: String, field: String, choice: String) -> String:
	if dirty or data.site or id not in data.heroes:
		return ""
	var hero: Dictionary = data.heroes[id]
	var build := build_for(id)
	var before := build.remaining()
	match field:
		"secondary":
			if not build.choose(choice): return ""
		"weapon":
			if not build.equip_weapon(choice): return ""
		"passive":
			if choice and not build.primary.find_passive(choice): return ""
			hero.passive = choice
			save()
			return ""
		_: return ""
	var changes := PackedStringArray()
	if field == "secondary" and hero.weapon != build.equipped.id:
		changes.append("Equipped " + build.equipped.title)
	hero.secondary = String(build.secondary.id) if build.secondary else ""
	hero.weapon = String(build.equipped.id)
	hero.attributes = build.ranks
	if build.remaining() > before:
		changes.append("Refunded %d points" % (build.remaining()-before))
	var removed := PackedStringArray()
	for key in hero.bar.duplicate():
		if not eligible(build,key):
			removed.append(rules[key].skill.title)
			hero.bar.erase(key)
			hero.manual.erase(key)
	if removed: changes.append("Unequipped " + ", ".join(removed))
	save()
	return "   ·   ".join(changes)

## A move within the bar changes priority. A new skill replaces its destination.
func place_skill(id: String, key: String, slot: int) -> bool:
	if dirty or data.site or id not in data.heroes or key not in data.learned:
		return false
	if slot < 0 or slot >= ACTIVE_SLOTS or not eligible(build_for(id),key):
		return false
	var hero: Dictionary = data.heroes[id]
	var bar: Array = hero.bar
	if key in bar:
		bar.erase(key)
	elif slot < bar.size():
		hero.manual.erase(bar[slot])
		bar.remove_at(slot)
	bar.insert(mini(slot,bar.size()),key)
	save()
	return true

func available(site: String) -> bool:
	match site:
		"road": return "accepted" in data.quests
		"wood": return "returned" in data.quests
		"mine": return "wood" in data.cleared
		"keep": return "mine" in data.cleared
	return false

func quest() -> void:
	if dirty or data.site:
		return
	if "accepted" not in data.quests:
		data.quests.append("accepted")
		data.message = "Clear the road in Windward Grasslands, then return to the village."
	elif "road" in data.cleared and "returned" not in data.quests:
		data.quests.append("returned")
		data.gold += Region.QUEST_GOLD
		var joined := _recruit("Mira")
		data.message = "Road cleared   ·   +%d gold   ·   " % Region.QUEST_GOLD
		if joined:
			data.message += "Mira joined. "
		data.message += "Train a skill before Alderwood."
	elif "wood" in data.cleared and "Rowan" not in data.heroes:
		_recruit("Rowan")
	else:
		return
	save()

func _recruit(id: String) -> bool:
	if id in data.heroes:
		return false
	var info: Array = Region.COMPANIONS[id]
	_join(id,info[0],info[1])
	data.message = id + " joined the party."
	return true

func recruit_all() -> void:
	if dirty or data.is_empty() or data.site:
		return
	var joined := PackedStringArray()
	for id in Region.COMPANIONS:
		if _recruit(id):
			joined.append(id)
	if not joined.is_empty():
		data.message = "Recruited " + ", ".join(joined)
		save()

func training_lock(key: String, id: String) -> String:
	if data.is_empty() or id not in data.heroes or not eligible(build_for(id),key):
		return "Unavailable"
	if key in data.learned:
		return "Learned"
	var tier := Progression.tier(key)
	if level(id) < tier.level:
		return "Requires level %d" % tier.level
	if tier.quest and tier.quest not in data.cleared:
		return "Defeat the Hollow Warden"
	if data.gold < tier.gold:
		return "Need %d more gold" % (tier.gold-data.gold)
	return ""

func buy(key: String, id := HERO) -> bool:
	if dirty or training_lock(key,id) or data.site:
		return false
	data.gold -= Progression.tier(key).gold
	data.learned.append(key)
	data.message = "Learned %s. Equip it in Party." % rules[key].skill.title
	save()
	return true

func unlock_all_skills() -> void:
	if dirty or data.is_empty() or data.site:
		return
	for key in rules:
		if key not in data.learned:
			data.learned.append(key)
	save()

func level_up_all() -> void:
	if dirty or data.is_empty() or data.site:
		return
	for id in data.roster:
		data.heroes[id].xp += Progression.needed(level(id))
	save()

func gain_gold() -> void:
	if dirty or data.is_empty() or data.site:
		return
	data.gold += CHEAT_GOLD
	save()

func toggle(id: String, key: String, manual := false) -> void:
	if dirty or data.site or id not in data.heroes or key not in data.learned:
		return
	var hero: Dictionary = data.heroes[id]
	if not eligible(build_for(id),key):
		return
	if manual and key in hero.bar:
		if key in hero.manual:
			hero.manual.erase(key)
		else:
			hero.manual.append(key)
	elif key in hero.bar:
		hero.bar.erase(key)
		hero.manual.erase(key)
	elif hero.bar.size() < ACTIVE_SLOTS:
		hero.bar.push_front(key)
	save()

func completed(site: String, key: String) -> bool:
	return site in data.cleared if key == "main" else site+"/"+key in data.side_wins

func current_mission() -> Dictionary:
	return Region.mission(data.site,data.mission)

func fight_index() -> int:
	var index: int = data.wave
	for stage in Region.route(data.site,data.mission):
		if stage == data.mission:
			break
		index += Region.mission(data.site,stage).waves.size()
	return index

func deploy(site: String, ids: Array, key := "main") -> bool:
	if dirty or data.site or not available(site) or ids.is_empty():
		return false
	if key not in Region.ENCOUNTERS[site] or key != Region.route(site,key).front() or ids.size() > Region.capacity(site,key):
		return false
	for id in ids:
		if not data.heroes.has(id) or ids.count(id) != 1:
			return false
	data.active = ids.duplicate()
	data.site = site
	data.mission = key
	data.wave = 0
	_lock()
	save()
	return true

func _lock() -> void:
	data.attempt += 1
	data.group = Region.lineup(data.site,data.wave,randi(),data.mission)

# Use the same acquisition order when validating duplicate skill bindings.
func _build_party(fight: EncounterDefinition, saved: Dictionary) -> void:
	for id in saved.active:
		fight.party.append(templates[saved.heroes[id].job])
	var setup := Setup.new(fight)
	fight.party.clear()
	fight.loadout = LoadoutPolicy.new()
	fight.loadout.active_slots = ACTIVE_SLOTS
	for i in saved.active.size():
		var id: String = saved.active[i]
		var hero: Dictionary = saved.heroes[id]
		var key := setup.formation[i]
		setup.builds[key] = _build_for(hero)
		setup.bars[key].clear()
		for skill in hero.bar:
			var binding := setup.acquire(rules[skill])
			setup.bars[key].append(binding)
			if skill in hero.manual:
				setup.reserved.append(binding)
		var unit := setup.combatant(key)
		unit.passive = setup.builds[key].primary.find_passive(hero.passive)
		unit.instance_id = StringName(id)
		unit.title = hero.job if id == HERO else id
		fight.party.append(unit)

func encounter() -> EncounterDefinition:
	var site := current_mission()
	var fight := EncounterDefinition.new()
	fight.id = StringName("story/%s/%d" % [data.site,data.attempt])
	fight.block_seed = String(fight.id)
	fight.title = site.name
	fight.enemy_level = site.level
	_build_party(fight,data)
	for kind in data.group:
		var enemy := Region.ENEMIES[kind].duplicate() as CombatantDefinition
		enemy.title = site.get("titles",{}).get(kind,enemy.title)
		enemy.max_health = maxi(1,roundi(enemy.max_health*site.power))
		fight.enemies.append(enemy)
	return fight

func prepare(state: BattleState) -> void:
	for i in data.active.size():
		var saved: Dictionary = data.vitals.get(data.active[i],{})
		if saved.is_empty():
			continue
		var unit := state.units[i]
		unit.health = int(saved.hp)
		unit.energy = saved.energy
		unit.adrenaline = int(saved.adrenaline)
		for slot in unit.loadout.slots:
			slot.work_remaining = saved.timers[String(slot.binding_id)]
	if data.has("statuses"): state.restore_statuses(data.statuses,Setup.CATALOG)

func _carry(state: BattleState) -> void:
	for i in data.active.size():
		var unit := state.units[i]
		var timers := {}
		for slot in unit.loadout.slots:
			timers[String(slot.binding_id)] = slot.work_remaining
		data.vitals[data.active[i]] = {"hp":maxi(unit.health,ceili(unit.max_health*0.2)),
			"energy":unit.energy,"adrenaline":unit.adrenaline,"timers":timers}

func resolve(attempt: int, state: BattleState) -> bool:
	if dirty or not data.site or attempt != data.attempt or not state.outcome:
		return false
	if String(state.encounter_id) != "story/%s/%d" % [data.site,attempt]:
		return false
	var site := current_mission()
	victory = {}
	if state.outcome == "Victory":
		victory = {"title":site.name,"wave":fight_index()+1,"count":Region.fight_count(data.site,data.mission),
			"wallet":data.gold,"gold":site.gold,"members":[],"recruit":""}
		var highest := 1
		for id in data.heroes:
			highest = maxi(highest,level(id))
		var gains := []
		for id in data.active:
			var xp := Region.gain(site.xp,level(id),highest,site.level)
			var before := level(id)
			var start_xp: int = data.heroes[id].xp
			data.heroes[id].xp += xp
			var job: String = data.heroes[id].job
			victory.members.append({"name":job if id == HERO else id,"job":job,"start":start_xp,
				"gain":xp,"bonus":xp-site.xp,"before":before,"after":level(id)})
			gains.append("%s +%d XP%s" % [id,xp," (Lv %d)" % level(id) if level(id)>before else ""])
		data.gold += site.gold
		data.message = "+%d gold   ·   " % site.gold + "   ·   ".join(gains)
		data.wave += 1
		state.save_statuses(data.get_or_add("statuses",{}))
		if data.wave < site.waves.size():
			_carry(state)
			_lock()
			save()
			return true
		if data.mission != "main":
			if not completed(data.site,data.mission):
				data.side_wins.append(data.site+"/"+data.mission)
		elif data.site not in data.cleared:
			data.cleared.append(data.site)
			var report: String = data.message
			if data.site == "mine" and _recruit("Garrick"):
				victory.recruit = "Garrick"
				data.message += "   " + report
		var route := Region.route(data.site,data.mission)
		var next := route.find(data.mission)+1
		if next < route.size():
			# Restore the party between stages, just as a village visit did.
			data.mission = route[next]
			data.wave = 0
			data.vitals.clear()
			_lock()
			save()
			return true
	else:
		data.message = "Defeat   ·   Back in Greenvale, fully recovered. Earlier rewards kept."
	data.erase("statuses")
	data.merge({"site":"","mission":"main","wave":0,"vitals":{},"group":[],"active":[]},true)
	save()
	return true

static func _count(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value >= 0 and value == int(value)

func valid(d: Dictionary) -> bool:
	if d.get("version") != SAVE_VERSION or not d.get("heroes") is Dictionary or not d.heroes.has(HERO):
		return false
	for key in ["wave","attempt","gold"]:
		if not _count(d.get(key)):
			return false
	for key in ["active","learned","group","quests","cleared","roster"]:
		if not d.get(key) is Array:
			return false
	if not d.get("vitals") is Dictionary or not d.get("message") is String or not d.get("site") is String:
		return false
	if d.roster.size() != d.heroes.size():
		return false
	if not d.get("mission") is String or not d.get("side_wins") is Array:
		return false
	for win in d.side_wins:
		if not win is String:
			return false
		var parts: PackedStringArray = win.split("/")
		if parts.size()!=2 or parts[0] not in Region.ENCOUNTERS or parts[1] not in Region.ENCOUNTERS[parts[0]]:
			return false
	for key in d.cleared:
		if not Region.SITES.has(key):
			return false
	for key in d.quests:
		if key not in ["accepted","returned"]:
			return false
	for skill in d.learned:
		if skill not in rules or d.learned.count(skill) != 1:
			return false
	for id in d.heroes:
		if d.roster.count(id) != 1:
			return false
		var h = d.heroes[id]
		if not h is Dictionary or not _count(h.get("xp")) or h.get("job") not in Region.STARTERS:
			return false
		var build := _build_for(h)
		if not build or not h.get("passive") is String or (h.passive and not build.primary.find_passive(h.passive)):
			return false
		if id != HERO and (id not in Region.COMPANIONS or Region.COMPANIONS[id][0] != h.job):
			return false
		if not h.get("bar") is Array or not h.get("manual") is Array or h.bar.size() > ACTIVE_SLOTS:
			return false
		for skill in h.bar:
			if skill not in d.learned or not eligible(build,skill) or h.bar.count(skill) != 1:
				return false
		for skill in h.manual:
			if skill not in h.bar:
				return false
	if d.has("statuses") and not BattleState.valid_statuses(d.statuses,Setup.CATALOG,d.active):
		return false
	if d.site.is_empty():
		return d.active.is_empty() and d.vitals.is_empty() and d.group.is_empty() and d.wave == 0
	if not Region.SITES.has(d.site) or d.active.is_empty():
		return false
	var mission: String = d.mission
	if mission not in Region.ENCOUNTERS[d.site]:
		return false
	var site := Region.mission(d.site,mission)
	if d.active.size() > Region.capacity(d.site,mission) or d.wave >= site.waves.size():
		return false
	if d.group != Region.lineup(d.site,d.wave,0,mission) and d.group != Region.lineup(d.site,d.wave,1,mission):
		return false
	for id in d.active:
		if not d.heroes.has(id) or d.active.count(id) != 1: return false
	if d.wave > 0:
		var fight := EncounterDefinition.new()
		_build_party(fight,d)
		return d.has("statuses") and BattleState.valid_party_resources(fight,Setup.CATALOG,d.statuses,d.vitals,"timers",false)
	return d.vitals.is_empty()
