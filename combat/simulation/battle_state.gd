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
		unit.block_rng.seed = ("%s/block/%d" % [encounter.block_seed if encounter.block_seed else String(encounter.id), unit.id]).hash()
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
		for index in member.loadout.slots.size():
			member.loadout.slots[index].work_remaining = prior.loadout.slots[index].work_remaining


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
