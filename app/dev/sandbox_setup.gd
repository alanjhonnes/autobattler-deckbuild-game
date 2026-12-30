extends RefCounted

const CATALOG = preload("res://content/catalog.tres")
const TABLE = preload("res://content/progression.tres")
const Build = preload("res://party/profession_build.gd")
const Arena = preload("res://combat/view/arena_definition.gd")
const EXAMPLES := [preload("res://app/dev/examples/focused_casting.tres"),
	preload("res://app/dev/examples/prepared_strikes.tres"),preload("res://app/dev/examples/measured_recovery.tres")]
const DEMOS := ["Example · Focused Casting", "Example · Prepared Strikes + Recovery"]
const CAPACITY := [9,9]
const SLOTS := 8

var units := {}
var weapons := {}
var passives := {}
var rules := {}
var arenas := {}
var teams := [[],[]]
var arena := String(preload("res://combat/view/arena.gd").DEFAULT.id)
var encounter := 0


func _init() -> void:
	for unit in CATALOG.units:
		units[String(unit.id)] = unit
		for rule in unit.priorities:
			rules[String(rule.skill.id)] = rule
	for rule in CATALOG.collectibles:
		rules[String(rule.skill.id)] = rule
	for skill: SkillDefinition in EXAMPLES:
		var rule := SkillRule.new()
		rule.skill = skill
		rules[String(skill.id)] = rule
	for weapon in CATALOG.weapons:
		weapons[String(weapon.id)] = weapon
	for profession in CATALOG.professions:
		for passive in profession.passives():
			if passive: passives[String(passive.id)] = passive
	for file in ResourceLoader.list_directory("res://content/arenas"):
		if file.ends_with(".tres"):
			var level = load("res://content/arenas/"+file)
			if level is Arena:
				arenas[String(level.id)] = level
	reset(0)


func entry(unit: CombatantDefinition) -> Dictionary:
	var order := []
	for rule in unit.priorities:
		order.append(String(rule.skill.id))
	order.resize(SLOTS)
	for i in SLOTS:
		if order[i] == null: order[i] = ""
	return {
		"id":String(unit.id), "weapon":String(unit.equipment.id), "secondary":"",
		"passive":String(unit.passive.id) if unit.passive else "", "skills":order,
		"level":1, "armor":unit.armor, "hp":100, "energy":100, "adrenaline":0,
		"ranks":{}, "invincible":false, "unlimited":false, "instant":false
	}


func reset(index: int) -> void:
	encounter = index
	var source := CATALOG.encounters[index]
	teams = [source.party.map(entry),source.enemies.map(entry)]


func demonstration(index: int) -> Dictionary:
	var hero := entry(units["Sorcerer" if index == 0 else "Warrior"])
	hero.skills.fill("")
	hero.passive = ""
	if index == 0:
		hero.skills[0] = String(EXAMPLES[0].id)
		hero.skills[1] = "fireball"
	else:
		hero.skills[0] = String(EXAMPLES[1].id)
		hero.skills[1] = String(EXAMPLES[2].id)
		hero.hp = 60
	var enemies := []
	for i in (3 if index == 0 else 1):
		var foe := entry(units["Hollow Warden"])
		foe.skills.fill("")
		foe.armor = 0
		enemies.append(foe)
	return {"arena":arena,"encounter":String(CATALOG.encounters[0].id),"teams":[[hero],enemies]}

func serialize() -> Dictionary:
	return {"arena":arena,"encounter":String(CATALOG.encounters[encounter].id),"teams":teams.duplicate(true)}


func _valid_unit(data: Variant) -> bool:
	if not data is Dictionary or not units.has(data.get("id")): return false
	if not weapons.has(data.get("weapon")): return false
	if data.get("passive") != "" and not passives.has(data.get("passive")): return false
	if not data.get("secondary") is String: return false
	if data.secondary and not CATALOG.find_profession(data.secondary): return false
	if not data.get("skills") is Array or data.skills.size() != SLOTS: return false
	for id in data.skills:
		if id != "" and not rules.has(id): return false
	for key in ["invincible","unlimited","instant"]:
		if not data.get(key) is bool: return false
	var limits := {"level":TABLE.max_level,"hp":100,"energy":100,"adrenaline":units[data.id].max_adrenaline,"armor":1000}
	for key in limits:
		if not _integer(data.get(key),1 if key in ["level","hp"] else 0,limits[key]): return false
		data[key] = int(data[key])
	if not data.get("ranks") is Dictionary: return false
	for key in data.ranks:
		if not _integer(data.ranks[key],0,Build.MAX_RANK): return false
		data.ranks[key] = int(data.ranks[key])
	return true


func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == int(value)


func restore(data: Variant) -> bool:
	if not data is Dictionary or not arenas.has(data.get("arena")): return false
	var index := CATALOG.encounters.find_custom(func(f): return String(f.id) == data.get("encounter"))
	if index < 0 or not data.get("teams") is Array or data.teams.size() != 2: return false
	var copy: Array = data.teams.duplicate(true)
	for side in 2:
		if not copy[side] is Array or copy[side].is_empty() or copy[side].size() > CAPACITY[side]: return false
		for member in copy[side]:
			if not _valid_unit(member): return false
	teams = copy
	arena = data.arena
	encounter = index
	return true


func restriction(data: Dictionary, id: String) -> String:
	if not id: return ""
	var base: CombatantDefinition = units[data.id]
	if not base.primary: return ""
	return rules[id].skill.requirement(base.primary,CATALOG.find_profession(data.secondary),weapons[data.weapon])


func _unit(data: Dictionary) -> CombatantDefinition:
	var base: CombatantDefinition = units[data.id]
	var unit := base.duplicate() as CombatantDefinition
	unit.weapon = weapons[data.weapon]
	unit.armor = data.armor
	unit.secondary = CATALOG.find_profession(data.secondary)
	unit.passive = passives.get(data.passive)
	unit.ranks = data.ranks.duplicate()
	unit.priorities = []
	for id in data.skills:
		if not id: continue
		var rule := rules[id].duplicate() as SkillRule
		rule.skill = rule.skill.prepared(unit.ranks)
		unit.priorities.append(rule)
	# Level one is the authored encounter. Higher levels use progression scaling.
	if base.primary:
		unit.max_health += TABLE.health_gain*(data.level-1)
	elif data.level > 1:
		unit = TABLE.enemy(unit,data.level)
	return unit


func snapshot() -> EncounterDefinition:
	var fight := EncounterDefinition.new()
	fight.id = CATALOG.encounters[encounter].id
	fight.title = "Battle Sandbox"
	fight.loadout = LoadoutPolicy.new()
	fight.loadout.active_slots = SLOTS
	for side in 2:
		for member in teams[side]:
			var unit := _unit(member)
			var roster := fight.enemies if side else fight.party
			unit.instance_id = StringName("sandbox_%d_%d" % [side,roster.size()])
			roster.append(unit)
	return fight


func apply(state: BattleState) -> void:
	var members: Array = teams[0]+teams[1]
	for unit in state.units:
		var data: Dictionary = members[unit.id]
		unit.health = ceili(unit.max_health*data.hp/100.0)
		unit.energy = unit.max_energy*data.energy/100.0
		unit.adrenaline = mini(data.adrenaline,unit.max_adrenaline)
		unit.invincible = data.invincible
		unit.unlimited_resources = data.unlimited
		unit.no_cooldowns = data.instant
