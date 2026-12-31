class_name BattleState
extends RefCounted

const HZ := 60
var context: BattleContext
var encounter_id: StringName
var title: String
var party_size: int
var active_capacity := 0
var focus_id := -1
var tick := 0
var units: Array[CombatantState] = []
var outcome := ""


static func ticks(seconds: float) -> int:
	return maxi(1, ceili(seconds * HZ - 0.000001)) if seconds > 0.0 else 0


func _init(encounter: EncounterDefinition) -> void:
	encounter_id = encounter.id
	title = encounter.title
	party_size = encounter.party.size()
	active_capacity = encounter.loadout.active_slots if encounter.loadout else preload("res://content/loadout.tres").active_slots
	for member in encounter.party:
		var unit := CombatantState.new(member, units.size(), false)
		unit.rear = units.size() > 0
		units.append(unit)
	for i in encounter.enemies.size():
		var enemy := CombatantState.new(encounter.enemies[i], units.size(), true)
		enemy.display_name = encounter.enemy_name(i)
		enemy.rear = i > 0
		units.append(enemy)
	context = BattleContext.new(self)
	for unit in units:
		unit.battle = context
		var seed_key := encounter.block_seed if encounter.block_seed else String(encounter.id)
		unit.block_rng.seed = ("%s/block/%d" % [seed_key, unit.id]).hash()
		unit.hit_rng.seed = ("%s/hit/%d" % [seed_key, unit.id]).hash()
	if encounter.opening_focus >= 0 and encounter.opening_focus < encounter.enemies.size():
		focus_id = party_size + encounter.opening_focus


## Route stages share immutable hero definitions in formation order. Copy only
## persistent values so an earlier encounter keeps its own final state.
func carry_party_from(previous: BattleState) -> void:
	assert(previous.outcome == "Victory" and previous.party_size == party_size)
	for i in party_size:
		var member := units[i]
		var prior := previous.units[i]
		assert(member.definition == prior.definition)
		member.health = prior.health
		member.energy = prior.energy
		member.adrenaline = prior.adrenaline
		var effects: Array[StatusInstance] = []
		for status in prior.statuses:
			var source := status.source_id if status.source_id < party_size else -1
			effects.append(StatusInstance.from_snapshot(status.snapshot(status.source_hero),status.definition,source))
		member.restore_statuses(effects)
		for index in member.loadout.slots.size():
			member.loadout.slots[index].work_remaining = prior.loadout.slots[index].work_remaining


## Party slots can change between fights. Persist hero identities, never enemy slots.
func save_statuses(saved: Dictionary) -> void:
	for i in party_size:
		var hero := String(units[i].definition.instance_id)
		var effects := []
		for status in units[i].statuses:
			var source := status.source_hero
			if status.source_id >= 0:
				source = String(units[status.source_id].definition.instance_id) if status.source_id < party_size else ""
			effects.append(status.snapshot(source))
		if effects.is_empty():
			saved.erase(hero)
		else:
			saved[hero] = effects


static func _definitions(catalog: ContentCatalog) -> Dictionary:
	var definitions := {}
	for status in catalog.statuses:
		definitions[String(status.id)] = status
	return definitions


static func _whole(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value) and value >= 0 and value == int(value)

static func valid_vitals(hp: Variant, energy: Variant, adrenaline: Variant, stats: CombatantState.Stats = null) -> bool:
	if not _whole(hp) or not _whole(adrenaline): return false
	if typeof(energy) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(energy) or energy < 0: return false
	return not stats or (hp <= stats.max_health and energy <= stats.max_energy and adrenaline <= stats.max_adrenaline)

# Both fixed-roster formats restore into a temporary battle so status modifiers
# participate in resource caps. Call after validating the status snapshots.
static func valid_party_resources(fight: EncounterDefinition, catalog: ContentCatalog, saved: Dictionary, resources: Dictionary, timer_key: String, allow_fallen: bool) -> bool:
	if resources.size() != fight.party.size(): return false
	var candidate := BattleState.new(fight)
	candidate.restore_statuses(saved,catalog)
	var alive := false
	for i in candidate.party_size:
		var unit := candidate.units[i]
		var hero = resources.get(String(unit.definition.instance_id))
		if not hero is Dictionary or not valid_vitals(hero.get("hp"),hero.get("energy"),hero.get("adrenaline"),unit.stats): return false
		if not allow_fallen and hero.hp == 0: return false
		alive = alive or hero.hp > 0
		if not SkillSlotState.valid_bindings(hero.get(timer_key),unit): return false
	return alive

static func valid_statuses(saved: Variant, catalog: ContentCatalog, heroes: Array) -> bool:
	if not saved is Dictionary:
		return false
	var definitions := _definitions(catalog)
	var attributes := {}
	for profession in catalog.professions:
		for attribute in profession.attributes: attributes[String(attribute)] = true
	for hero in saved:
		if hero not in heroes or not saved[hero] is Array:
			return false
		var order := 0
		var counts := {}
		var has_stance := false
		var weapon_slots := {}
		var independent := 0
		for effect in saved[hero]:
			if not effect is Dictionary or not effect.get("id") is String or effect.id not in definitions:
				return false
			if not effect.get("skill") is String or not effect.get("source") is String or (effect.source and effect.source not in heroes):
				return false
			if not effect.get("binding","") is String or not effect.get("triggers",{}) is Dictionary: return false
			var definition: StatusDefinition = definitions[effect.id]
			for key in ["source_types","carried_types"]:
				var ids = effect.get(key,[])
				if not ids is Array: return false
				for id in ids:
					if not id is String or StringName(id) not in SkillTypeRegistry.IDS: return false
			var types: Array = effect.get("carried_types",[])
			if "enhancement" in types or "imbuement" in types:
				var slot := "imbuement" if "imbuement" in types else "enhancement"
				if weapon_slots.has(slot): return false
				weapon_slots[slot] = true
			var ranks = effect.get("trigger_ranks",{})
			if not ranks is Dictionary: return false
			for key in ranks:
				if typeof(key) not in [TYPE_STRING,TYPE_STRING_NAME] or not attributes.has(key) or not _whole(ranks[key]): return false
				if catalog.progression and ranks[key] > catalog.progression.prices.size(): return false
			if definition.category == StatusDefinition.Category.STANCE:
				if has_stance: return false
				has_stance = true
			if definition.stacking != StatusDefinition.Stacking.INDEPENDENT:
				if counts.has(effect.id): return false
				counts[effect.id] = 1
			else:
				independent += 1
				if independent > CombatantState.MAX_INDEPENDENT_STACKS: return false
				counts[effect.id] = counts.get(effect.id,0) + 1
				if definition.max_stacks and counts[effect.id] > definition.max_stacks: return false
			var rules := {}
			for rule in definition.reactions: rules[String(rule.key)] = rule
			for key in effect.get("triggers",{}):
				var counters = effect.triggers[key]
				if not rules.has(key) or not counters is Array or counters.size() != 2: return false
				for value in counters:
					if not _whole(value): return false
				var rule: TriggeredReaction = rules[key]
				if counters[0] == 0 and counters[1] > 0: return false
				if counters[1] > BattleState.ticks(rule.cooldown) or (rule.activation_limit and counters[0] > rule.activation_limit): return false
			if definition is EmpowermentDefinition:
				if not _whole(effect.get("uses")) or effect.uses < 1 or effect.uses > definition.uses: return false
				if not effect.get("bonuses") is Array or effect.bonuses.size() != definition.bonuses.size(): return false
				for i in effect.bonuses.size():
					var bonus = effect.bonuses[i]
					if not bonus is Array or bonus.size() != 3 or not _whole(bonus[0]) or not _whole(bonus[1]): return false
					if bonus[0] != definition.bonuses[i].stat or bonus[1] != definition.bonuses[i].operation: return false
					if typeof(bonus[2]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(bonus[2]): return false
					if bonus[1] == EmpowermentModifier.Modifier.Operation.MULTIPLY and bonus[2] < 0: return false
					if bonus[0] == EmpowermentModifier.Stat.ENERGY_REFUND and (bonus[2] <= 0 or bonus[2] > 1): return false
			var remainder = effect.get("damage_remainder",0.0)
			if typeof(remainder) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(remainder) or absf(remainder) > 0.5: return false
			for key in ["potency","elapsed","remaining","duration","order"]:
				var value = effect.get(key)
				if not _whole(value):
					return false
			if effect.duration == 0 and definition.requires_timer(): return false
			var extra = effect.get("extension",0)
			if not _whole(extra) or extra > 2147483647: return false
			var extends_timer := definition.stacking == StatusDefinition.Stacking.EXTEND_DURATION
			if extra and (effect.duration <= 0 or (not extends_timer and definition.category != StatusDefinition.Category.AILMENT)): return false
			if definition.merges():
				if effect.potency > definition.potency_limit() or effect.duration + extra > definition.duration_limit(): return false
			if effect.order <= order or effect.remaining > effect.duration + extra or (effect.duration > 0 and effect.remaining == 0):
				return false
			order = int(effect.order)
	return true


func restore_statuses(saved: Dictionary, catalog: ContentCatalog) -> void:
	if saved.is_empty():
		return
	var definitions := _definitions(catalog)
	var slots := {}
	for i in party_size:
		slots[String(units[i].definition.instance_id)] = i
	for hero in slots:
		var effects: Array[StatusInstance] = []
		for effect in saved.get(hero,[]):
			effects.append(StatusInstance.from_snapshot(effect,definitions[effect.id],slots.get(effect.source,-1)))
		units[slots[hero]].restore_statuses(effects)


func fallen_heroes() -> Array[String]:
	var fallen: Array[String] = []
	for i in party_size:
		if units[i].health == 0:
			fallen.append(String(units[i].definition.instance_id))
	return fallen


func is_rear(unit: CombatantState) -> bool:
	return unit.rear


func first_living(hostile: bool) -> CombatantState:
	for unit in units:
		if unit.hostile == hostile and unit.health > 0:
			return unit
	return null
