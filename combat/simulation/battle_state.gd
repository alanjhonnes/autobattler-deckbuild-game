class_name BattleState
extends RefCounted

const HZ := 60
var encounter_id: StringName
var title: String
var party_size: int
var active_capacity := 0
var focus_id := -1
var tick := 0
var units: Array[CombatantState] = []
var outcome := ""


static func ticks(seconds: float) -> int:
	return maxi(0, ceili(seconds * HZ - 0.000001))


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
	for unit in units:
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


static func valid_statuses(saved: Variant, catalog: ContentCatalog, heroes: Array) -> bool:
	if not saved is Dictionary:
		return false
	var definitions := _definitions(catalog)
	for hero in saved:
		if hero not in heroes or not saved[hero] is Array:
			return false
		var order := 0
		for effect in saved[hero]:
			if not effect is Dictionary or not effect.get("id") is String or effect.id not in definitions:
				return false
			if not effect.get("skill") is String or not effect.get("source") is String or (effect.source and effect.source not in heroes):
				return false
			for key in ["potency","elapsed","remaining","duration","order"]:
				var value = effect.get(key)
				if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value < 0 or value != int(value):
					return false
			if effect.order <= order or effect.remaining > effect.duration or (effect.duration > 0 and effect.remaining == 0):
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
