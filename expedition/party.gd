extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const CATALOG = Setup.CATALOG
const ACTIVE_LIMIT := 3
var setup: Setup
var active: Array[String] = []
var vitals := {}
var statuses := {}
var fallen: Array[String] = []
var timers := {}
var professions: Array[String] = []
var skills := {}
var xp := 0

func _init() -> void:
	for rule in CATALOG.collectibles:
		skills[String(rule.skill.id)] = rule

func _make_setup() -> Setup:
	var source := EncounterDefinition.new()
	source.id = &"expedition"
	var templates := CATALOG.playable()
	for id in professions:
		source.party.append(templates[id])
	var result := Setup.new(source)
	result.primary_locked = true
	result.passive_pool.clear()
	result.passive_slots.clear()
	# Practice reserves must not become free Expedition inventory.
	for key in result.rules.keys():
		if not result.owner(key):
			result.rules.erase(key)
			result.copies.erase(key)
	for key in skills:
		result.starting_rules[StringName(key)] = skills[key]
	return result

func recruit(id: String) -> void:
	professions.append(id)
	var next := _make_setup()
	var key: String = next.formation.back()
	if setup:
		# Keep copy IDs stable even if loot already includes this recruit's skills.
		setup.roster[key] = next.roster[key]
		setup.original[key] = next.original[key]
		setup.builds[key] = next.builds[key]
		setup.formation.append(key)
		setup.bars[key] = []
		setup.grant_passive(key)
		for rule in setup.roster[key].priorities:
			setup.bars[key].append(setup.acquire(rule))
	else:
		setup = next
	if active.size() < ACTIVE_LIMIT:
		active.append(key)
	setup.set_level(1 + xp/100)

func serialize() -> Dictionary:
	return {"classes":professions,"active":active,"hp":vitals,"fallen":fallen,"timers":timers,"xp":xp,"setup":setup.serialize(),"starting_passive":setup.starting_passive,"statuses":statuses.duplicate(true)}

func restore(data: Dictionary, starter_reward := false, unlocked := []) -> bool:
	var candidate := new()
	if not candidate._restore(data,starter_reward,unlocked): return false
	setup = candidate.setup
	active = candidate.active
	professions = candidate.professions
	fallen = candidate.fallen
	statuses = candidate.statuses
	vitals = candidate.vitals
	timers = candidate.timers
	xp = candidate.xp
	return true

func _restore(data: Dictionary, starter_reward: bool, unlocked: Array) -> bool:
	if not data.get("classes") is Array or data.classes.is_empty() or not data.get("active") is Array:
		return false
	for id in data.classes:
		if not id is String or not CATALOG.playable().has(id):
			return false
	professions.assign(data.classes)
	setup = _make_setup()
	var school = data.get("starting_passive","")
	if not school is String or (school and school not in unlocked):
		return false
	# Older runs could equip a foreign passive under the special "starter" key.
	# Retire that copy without changing the rest of the saved party.
	if school and school!=professions[0]:
		if not data.get("setup") is Dictionary or not data.setup.get("passives") is Dictionary:
			return false
		data = data.duplicate(true)
		var starter := setup.formation[0]
		if data.setup.passives.get(starter)=="starter":
			data.setup.passives.erase(starter)
	elif school:
		setup.add_starting_passive(school)
	for i in setup.formation.size():
		if i > 0 or starter_reward: setup.grant_passive(setup.formation[i])
	if not setup.restore(data.get("setup"), false) or data.active.size() != mini(ACTIVE_LIMIT,professions.size()):
		return false
	active.clear()
	for key in data.active:
		if not key is String or key in active or not setup.roster.has(key):
			return false
		active.append(key)
	if not data.get("hp") is Dictionary or not data.get("timers") is Dictionary:
		return false
	for key in data.hp:
		var stats = data.hp[key]
		if not setup.roster.has(key) or not stats is Array or stats.size() != 3:
			return false
		if not BattleState.valid_vitals(stats[0],stats[1],stats[2]) or stats[0] < 1:
			return false
	for key in data.timers:
		if not key is String:
			return false
		var skill: SkillDefinition
		if key.begins_with("basic/"):
			var hero: String = key.trim_prefix("basic/")
			if not setup.roster.has(hero): return false
			skill = setup.roster[hero].basic_attack
		elif key.begins_with("copy/"):
			var copy: String = key.trim_prefix("copy/")
			if not setup.copies.has(copy): return false
			skill = setup.copies[copy].rule.skill
		if not skill or not SkillSlotState.valid_timer(data.timers[key],skill): return false
	if typeof(data.get("xp")) not in [TYPE_FLOAT,TYPE_INT] or int(data.xp) != data.xp:
		return false
	if not data.get("fallen",[]) is Array:
		return false
	fallen.clear()
	for key in data.get("fallen",[]):
		if not key is String or not setup.roster.has(key) or key in fallen:
			return false
		fallen.append(key)
	if not BattleState.valid_statuses(data.get("statuses",{}),CATALOG,setup.formation):
		return false
	statuses = data.get("statuses",{}).duplicate(true)
	vitals = data.hp
	timers = data.timers
	xp = int(data.get("xp",-1))
	return xp >= 0 and setup.level == mini(20,1 + xp/100)

func deploy(fight: EncounterDefinition) -> void:
	fight.loadout = setup.policy
	for hero in active:
		fight.party.append(setup.combatant(hero))

func _timer(hero: String, binding: StringName) -> String:
	return "basic/"+hero if binding == &"basic" else String(binding)

func apply(state: BattleState) -> void:
	for i in active.size():
		var hero := active[i]
		var unit := state.units[i]
		if vitals.has(hero):
			var saved: Array = vitals[hero]
			unit.health = mini(int(saved[0]),unit.max_health)
			unit.energy = minf(saved[1], unit.max_energy)
			unit.adrenaline = mini(int(saved[2]), unit.max_adrenaline)
		for slot in unit.loadout.slots:
			slot.work_remaining = timers.get(_timer(hero,slot.binding_id),0)
	state.restore_statuses(statuses,CATALOG)

static func carry_between_fights(state: BattleState, previous: BattleState) -> void:
	state.carry_party_from(previous)
	for i in state.party_size:
		var unit := state.units[i]
		unit.health = maxi(unit.health,ceili(unit.max_health*0.2))

func victory(state: BattleState, gain: int) -> void:
	state.save_statuses(statuses)
	fallen = state.fallen_heroes()
	var previous_caps := {}
	for hero in vitals:
		if hero not in active:
			previous_caps[hero] = setup.builds[hero].stats_for(setup.roster[hero]).max_health
	xp += gain
	setup.set_level(1 + xp/100)
	for hero in previous_caps:
		var maximum := setup.builds[hero].stats_for(setup.roster[hero]).max_health
		var growth := maximum - int(previous_caps[hero])
		vitals[hero][0] = clampi(int(vitals[hero][0]) + growth, ceili(maximum * 0.2), maximum)
	for i in active.size():
		var hero := active[i]
		var unit := state.units[i]
		var maximum := setup.builds[hero].stats_for(setup.roster[hero]).max_health
		var floor_hp := ceili(maximum * 0.2)
		var hp := maxi(floor_hp, unit.health + maximum - unit.max_health if unit.health else 0)
		vitals[hero] = [hp,unit.energy,unit.adrenaline]
		for slot in unit.loadout.slots:
			timers[_timer(hero,slot.binding_id)] = slot.work_remaining

func rest() -> void:
	vitals.clear()
	statuses.clear()
	timers.clear()

func risk_lesson() -> void:
	xp += 100
	setup.set_level(1 + xp/100)
	for hero in active:
		var unit := setup.builds[hero].stats_for(setup.roster[hero])
		var saved: Array = vitals.get(hero,[unit.max_health,unit.max_energy,0])
		saved[0] = maxi(1,ceili(saved[0]*0.6))
		vitals[hero] = saved
