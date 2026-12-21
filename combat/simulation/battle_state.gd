class_name BattleState
extends RefCounted

const HZ := 60
var title: String
var party_size: int
var focus_id := -1
var tick := 0
var units: Array[CombatantState] = []
var outcome := ""


static func ticks(seconds: float) -> int:
	return maxi(0, ceili(seconds * HZ - 0.000001))


func _init(encounter: EncounterDefinition) -> void:
	title = encounter.title
	party_size = encounter.party.size()
	for member in encounter.party:
		units.append(CombatantState.new(member, units.size(), false))
	for i in encounter.enemies.size():
		var enemy := CombatantState.new(encounter.enemies[i], units.size(), true)
		enemy.display_name = encounter.enemy_name(i)
		units.append(enemy)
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
			member.loadout.slots[index].remaining = prior.loadout.slots[index].remaining


func is_rear(unit: CombatantState) -> bool:
	return unit.id > (party_size if unit.hostile else 0)


func first_living(hostile: bool) -> CombatantState:
	for unit in units:
		if unit.hostile == hostile and unit.health > 0:
			return unit
	return null
