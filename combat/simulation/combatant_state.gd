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
var rear := false
var health: int
var energy: float
var adrenaline := 0
var statuses: Array[StatusInstance] = []
var status_sequence := 0
var reactions: Array[CombatReaction] = []
var reaction_depth := 0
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
	for i in loadout.slots.size():
		if i < data.copy_ids.size():
			loadout.slots[i].binding_id = StringName("copy/" + String(data.copy_ids[i]))
		elif i < data.priorities.size():
			loadout.slots[i].binding_id = StringName("authored/%d" % i)
		else:
			loadout.slots[i].binding_id = &"basic"


func health_ratio() -> float:
	return float(health) / definition.max_health


func has_status(id: StringName) -> bool:
	for status in statuses:
		if status.definition.id == id: return true
	return false


func in_category(category: StatusDefinition.Category) -> Array[StatusInstance]:
	var result: Array[StatusInstance] = []
	for status in statuses:
		if status.definition.category == category: result.append(status)
	return result


func apply_status(data: StatusDefinition, source: int, potency := 0, seconds := -1.0) -> StatusApplicationResult:
	var result := StatusApplicationResult.new()
	var duration := data.duration if seconds < 0 else seconds
	if data.stacking != StatusDefinition.Stacking.INDEPENDENT:
		for existing in statuses:
			if existing.definition.id == data.id:
				result.instance = existing
				if data.stacking == StatusDefinition.Stacking.UNIQUE: return result
				existing.potency = potency
				existing.source_id = source
				existing.timed = duration > 0
				existing.remaining = BattleState.ticks(duration)
				result.applied = true
				result.refreshed = true
				return result
	status_sequence += 1
	result.instance = StatusInstance.new(data, source, potency, duration, status_sequence)
	statuses.append(result.instance)
	result.applied = true
	return result


func remove_status(id: StringName) -> void:
	for i in range(statuses.size()-1, -1, -1):
		if statuses[i].definition.id == id: statuses.remove_at(i)


func stat(key: CombatStat.Type, base: float) -> float:
	var result := base
	for status in statuses:
		result += float(status.definition.modifiers.get(key, 0.0))
	return result


func notify(hook: CombatReaction.Hook, context: EffectContext, result: Variant = null) -> void:
	if reaction_depth >= 16:
		push_error("Combat reaction depth exceeded")
		return
	reaction_depth += 1
	for reaction in reactions.duplicate():
		reaction.react(hook, context, result)
	reaction_depth -= 1


func clear_temporary() -> void:
	pending = null
	action = null
	statuses.clear()
	delays.clear()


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



func status_value(identity: StringName) -> int:
	for status in statuses:
		if status.definition.id == identity: return status.potency
	return 0

func status_time(identity: StringName) -> int:
	for status in statuses:
		if status.definition.id == identity: return status.remaining
	return 0

func activation_time(skill: SkillDefinition) -> float:
	match skill.timing:
		SkillDefinition.Timing.INSTANT: return 0.0
		SkillDefinition.Timing.CAST:
			var speed := stat(CombatStat.Type.CAST_SPEED, definition.cast_speed)
			return skill.cast_time / speed if speed > 0 else INF
		_:
			var speed := stat(CombatStat.Type.ATTACK_SPEED, definition.attack_speed) * skill.weapon_speed
			var time := definition.equipment.attack_time
			return time / speed if speed > 0 else INF
