extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const TABLE = preload("res://content/progression.tres")
var initial: Dictionary
var party: Setup
var fights: Array[EncounterDefinition]
var completed := 0
var xp := 0
var at_camp := false
var finished := false
var resources := {}
var statuses := {}
var fallen: Array[String] = []
var reward := 0

func _init(setup: Setup) -> void:
	assert(TABLE.valid())
	initial = setup.serialize()
	party = Setup.new(setup.source, setup.catalog)
	restart()


func restart() -> void:
	party.restore(initial)
	party.primary_locked = true
	fights = party.route()
	xp = TABLE.thresholds[party.level-1]
	completed = 0
	reward = 0
	at_camp = false
	finished = false
	resources.clear()
	statuses.clear()
	fallen.clear()


func current() -> EncounterDefinition:
	var fight := fights[completed]
	fight.party.assign(party.snapshot().party)
	return fight


func apply_resources(state: BattleState) -> void:
	if resources.is_empty():
		state.restore_statuses(statuses,party.catalog)
		return
	for i in state.party_size:
		var unit := state.units[i]
		var saved: Dictionary = resources[String(unit.definition.instance_id)]
		unit.health = int(saved.hp)
		unit.energy = saved.energy
		unit.adrenaline = int(saved.adrenaline)
		for slot in unit.loadout.slots:
			slot.work_remaining = saved.cooldowns[slot.binding_id]
	state.restore_statuses(statuses,party.catalog)


func resolve(stage: int, state: BattleState) -> void:
	if finished or at_camp or completed != stage or not state.outcome:
		return
	if state.outcome != "Victory":
		finished = true
		return
	reward = TABLE.reward(initial.level, completed)
	xp += reward
	var old := party.level
	party.set_level(TABLE.level(xp))
	completed += 1
	finished = completed == fights.size()
	at_camp = TABLE.camp(completed)
	fallen = state.fallen_heroes()
	state.save_statuses(statuses)
	resources.clear()
	# Fresh combat states already start fully recovered, including at camp.
	if at_camp or finished:
		return
	for i in state.party_size:
		var unit := state.units[i]
		var timers := {}
		for slot in unit.loadout.slots:
			timers[String(slot.binding_id)] = slot.work_remaining
		var key := String(unit.definition.instance_id)
		var maximum := party.builds[key].stats_for(party.roster[key]).max_health
		var gain := maximum - unit.max_health if unit.health and party.level != old else 0
		resources[String(unit.definition.instance_id)] = {"hp": unit.health + gain, "energy": unit.energy,
			"adrenaline": unit.adrenaline, "cooldowns": timers}


func serialize() -> Dictionary:
	if finished:
		return {"version":2, "finished":true}
	return {"version":2, "initial":initial, "party":party.serialize(), "completed":completed,
		"xp":xp, "camp":at_camp, "fallen":fallen.duplicate(), "resources":resources.duplicate(true),
		"statuses":statuses.duplicate(true)}


static func _integer(value: Variant, maximum: int) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value >= 0 and value <= maximum and int(value) == value


func restore(data: Dictionary) -> bool:
	if data.get("version") != 2 or not _integer(data.get("completed"), TABLE.length - 1):
		return false
	var start := Setup.new(party.source, party.catalog)
	var saved := Setup.new(party.source, party.catalog)
	if not start.restore(data.get("initial")) or not saved.restore(data.get("party")):
		return false
	var count := int(data.completed)
	var expected: int = TABLE.thresholds[start.level-1]
	for i in count:
		expected += TABLE.reward(start.level, i)
	if data.get("xp") != expected or saved.level != TABLE.level(expected):
		return false
	if not data.get("camp") is bool or (data.camp and not TABLE.camp(count)):
		return false
	if not data.get("resources") is Dictionary or start.formation != saved.formation:
		return false
	for hero in start.formation:
		if start.builds[hero].primary.id != saved.builds[hero].primary.id:
			return false
	var carry: Dictionary = data.resources
	if count == 0 or TABLE.camp(count):
		if not carry.is_empty():
			return false
	else:
		if carry.size() != saved.formation.size():
			return false
		var alive := false
		for unit in saved.snapshot().party:
			var hero = carry.get(String(unit.instance_id))
			var stats := CombatantState.Stats.new(unit)
			if not hero is Dictionary or not _integer(hero.get("hp"),stats.max_health) or not _integer(hero.get("adrenaline"),stats.max_adrenaline):
				return false
			alive = alive or hero.hp > 0
			if typeof(hero.get("energy")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(hero.energy) or hero.energy < 0 or hero.energy > stats.max_energy:
				return false
			if not hero.get("cooldowns") is Dictionary:
				return false
			for slot in CombatantState.new(unit,0,false).loadout.slots:
				var ticks = hero.cooldowns.get(slot.binding_id)
				if typeof(ticks) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(ticks) or ticks < 0 or ticks > BattleState.ticks(slot.definition.cooldown):
					return false
		if not alive:
			return false
	if not data.get("fallen",[]) is Array:
		return false
	var defeated: Array[String] = []
	for key in data.get("fallen",[]):
		if not key is String or key not in saved.formation or key in defeated:
			return false
		defeated.append(key)
	if not BattleState.valid_statuses(data.get("statuses",{}),saved.catalog,saved.formation):
		return false
	statuses = data.get("statuses",{}).duplicate(true)
	fallen = defeated
	initial = start.serialize()
	party = saved
	party.primary_locked = true
	fights = start.route()
	completed = count
	xp = expected
	resources = carry.duplicate(true)
	at_camp = data.camp
	finished = false
	return true
