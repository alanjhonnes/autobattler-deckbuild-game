extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const CATALOG = Setup.CATALOG
var setup: Setup
var active: Array[String] = []
var vitals := {}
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
		for rule in setup.roster[key].priorities:
			setup.bars[key].append(setup.acquire(rule))
	else:
		setup = next
	if active.size() < 3:
		active.append(key)
	setup.set_level(1 + xp/100)

func serialize() -> Dictionary:
	return {"classes":professions,"active":active,"hp":vitals,"timers":timers,"xp":xp,"setup":setup.serialize()}

func restore(data: Dictionary) -> bool:
	if not data.get("classes") is Array or data.classes.is_empty() or not data.get("active") is Array:
		return false
	for id in data.classes:
		if not id is String or not CATALOG.playable().has(id):
			return false
	professions.assign(data.classes)
	setup = _make_setup()
	if not setup.restore(data.get("setup")) or data.active.size() != mini(3,professions.size()):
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
		for n in stats:
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or n < 0:
				return false
		if stats[0] < 1:
			return false
	for key in data.timers:
		if not key is String:
			return false
		if key.begins_with("basic/"):
			if not setup.roster.has(key.trim_prefix("basic/")):
				return false
		elif not key.begins_with("copy/") or not setup.copies.has(key.trim_prefix("copy/")):
			return false
		var ticks = data.timers[key]
		if typeof(ticks) not in [TYPE_FLOAT,TYPE_INT] or ticks < 0 or int(ticks) != ticks:
			return false
	if typeof(data.get("xp")) not in [TYPE_FLOAT,TYPE_INT] or int(data.xp) != data.xp:
		return false
	vitals = data.hp
	timers = data.timers
	xp = int(data.get("xp",-1))
	return xp >= 0 and setup.level == mini(20,1 + xp/100)

func deploy(fight: EncounterDefinition) -> void:
	var snapshot := setup.snapshot()
	fight.loadout = setup.policy
	for hero in active:
		fight.party.append(snapshot.party[setup.formation.find(hero)])

func _timer(hero: String, binding: StringName) -> String:
	return "basic/"+hero if binding == &"basic" else String(binding)

func apply(state: BattleState) -> void:
	for i in active.size():
		var hero := active[i]
		var unit := state.units[i]
		if vitals.has(hero):
			var saved: Array = vitals[hero]
			unit.health = mini(int(saved[0]),unit.definition.max_health)
			unit.energy = saved[1]
			unit.adrenaline = int(saved[2])
		for slot in unit.loadout.slots:
			slot.remaining = int(timers.get(_timer(hero,slot.binding_id),0))

func victory(state: BattleState, gain: int) -> void:
	var previous := setup.level
	xp += gain
	setup.set_level(1 + xp/100)
	var growth: int = (setup.level-previous)*Setup.TABLE.health_gain
	for hero in vitals:
		if hero not in active:
			var maximum := setup.builds[hero].configure(setup.roster[hero]).max_health
			vitals[hero][0] = maxi(ceili(maximum*0.2),int(vitals[hero][0])+growth)
	for i in active.size():
		var hero := active[i]
		var unit := state.units[i]
		var floor_hp := ceili((unit.definition.max_health + growth)*0.2)
		var hp := maxi(floor_hp,unit.health+growth if unit.health else 0)
		vitals[hero] = [hp,unit.energy,unit.adrenaline]
		for slot in unit.loadout.slots:
			timers[_timer(hero,slot.binding_id)] = slot.remaining

func rest() -> void:
	vitals.clear()
	timers.clear()

func risk_lesson() -> void:
	xp += 100
	setup.set_level(1 + xp/100)
	for hero in active:
		var unit := setup.builds[hero].configure(setup.roster[hero])
		var saved: Array = vitals.get(hero,[unit.max_health,unit.max_energy,0])
		saved[0] = maxi(1,ceili(saved[0]*0.6))
		vitals[hero] = saved
