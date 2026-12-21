class_name CombatantState
extends RefCounted

class Pending:
	var slot: SkillSlotState
	var target_id: int

	func _init(selected: SkillSlotState, recipient: int) -> void:
		slot = selected
		target_id = recipient


var pending: Pending
var definition: CombatantDefinition
var display_name: String
var id: int
var hostile: bool
var health: int
var energy: float
var adrenaline := 0
var statuses: Dictionary[StringName, bool] = {}
var ailments: Array[AilmentStack] = []
var guard := 0
var protection_source := -1
var protection := 0
var protection_ticks := 0
var loadout: UnitSkillLoadout
var action: ActiveAction
var delays: Array[AftercastState] = []


func _init(data: CombatantDefinition, index: int, enemy: bool) -> void:
	definition = data
	display_name = data.title
	id = index
	hostile = enemy
	health = data.max_health
	energy = data.max_energy
	var skills: Array[SkillDefinition] = []
	for rule in data.priorities:
		skills.append(rule.skill)
	skills.append(data.basic_attack)
	loadout = UnitSkillLoadout.new(skills)


func health_ratio() -> float:
	return float(health) / definition.max_health


func has_status(status: StringName) -> bool:
	match status:
		&"Guard":
			return guard > 0
		&"Aegis":
			return protection_ticks > 0
		&"Poison":
			return not ailments.is_empty()
	return statuses.has(status)


func clear_temporary() -> void:
	pending = null
	guard = 0
	action = null
	ailments.clear()
	statuses.clear()
	delays.clear()
	protection_source = -1
	protection = 0
	protection_ticks = 0


func can_pay(skill: SkillDefinition) -> bool:
	return skill.energy_cost >= 0 and skill.adrenaline_cost >= 0 and energy >= skill.energy_cost and adrenaline >= skill.adrenaline_cost


func pay(skill: SkillDefinition) -> bool:
	if not can_pay(skill):
		return false
	energy -= skill.energy_cost
	adrenaline -= skill.adrenaline_cost
	return true


func advance() -> void:
	energy = minf(definition.max_energy, energy + definition.regeneration / BattleState.HZ)
	loadout.advance_cooldowns(1)
	for i in range(delays.size() - 1, -1, -1):
		delays[i].remaining -= 1
		if delays[i].remaining <= 0:
			delays.remove_at(i)


func end_action(completed: bool) -> void:
	action.slot.start_cooldown()
	if completed and action.aftercast_ticks > 0:
		delays.append(AftercastState.new(action.aftercast_ticks))
	action = null
