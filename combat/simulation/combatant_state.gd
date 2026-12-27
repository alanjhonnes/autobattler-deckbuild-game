class_name CombatantState
extends RefCounted

class Pending:
	var slot: SkillSlotState
	var target_id: int

	func _init(selected: SkillSlotState, recipient: int) -> void:
		slot = selected
		target_id = recipient


const Stats = preload("res://combat/simulation/stat_resolver.gd")
const Stat = CombatStat.Type
var stats: Stats
var max_health: int:
	get: return stats.max_health
var max_energy: int:
	get: return stats.max_energy
var max_adrenaline: int:
	get: return stats.max_adrenaline

var block_rng := RandomNumberGenerator.new()
var hit_rng := RandomNumberGenerator.new()
var pending: Pending
var definition: CombatantDefinition
var display_name: String
var id: int
var hostile: bool
var rear := false
var health: int
var invincible := false
var unlimited_resources := false
var no_cooldowns := false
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
	stats = Stats.new(data, statuses)
	health = max_health
	energy = max_energy
	var skills: Array[SkillDefinition] = []
	for rule in data.priorities:
		skills.append(rule.skill)
	skills.append(data.basic_attack)
	loadout = UnitSkillLoadout.new(skills)
	loadout.passive = data.passive
	if loadout.passive:
		reactions.append(preload("res://combat/simulation/passive_reaction.gd").new(loadout.passive, id))
	for i in loadout.slots.size():
		if i < data.copy_ids.size():
			loadout.slots[i].binding_id = StringName("copy/" + String(data.copy_ids[i]))
		elif i < data.priorities.size():
			loadout.slots[i].binding_id = StringName("authored/%d" % i)
		else:
			loadout.slots[i].binding_id = &"basic"


func health_ratio() -> float:
	return float(health) / max_health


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
	if data.category == StatusDefinition.Category.STANCE:
		if source != id or duration <= 0: return result
		for stance in in_category(StatusDefinition.Category.STANCE):
			if stance.definition.id != data.id:
				statuses.erase(stance)
			else:
				stance.elapsed = 0
	if data.stacking != StatusDefinition.Stacking.INDEPENDENT:
		for existing in statuses:
			if existing.definition.id == data.id:
				result.instance = existing
				if data.stacking == StatusDefinition.Stacking.UNIQUE: return result
				existing.potency = potency
				existing.source_id = source
				existing.reset_duration(duration)
				result.applied = true
				result.refreshed = true
				return result
	status_sequence += 1
	result.instance = StatusInstance.new(data, source, potency, duration, status_sequence)
	statuses.append(result.instance)
	_stats_changed()
	result.applied = true
	return result


func remove_status(identity: StringName) -> void:
	for status in statuses.duplicate():
		if status.definition.id == identity: remove_instance(status)


func remove_instance(status: StatusInstance) -> void:
	statuses.erase(status)
	_stats_changed()


func _stats_changed() -> void:
	stats.invalidate()
	# Increasing capacity never grants resources. A lower cap discards only excess.
	health = mini(health, max_health)
	energy = minf(energy, max_energy)
	adrenaline = mini(adrenaline, max_adrenaline)


func ordered_statuses() -> Array[StatusInstance]:
	var ordered := statuses.duplicate()
	if ordered.size() > 1: ordered.sort_custom(StatusInstance.before)
	return ordered


func notify(hook: CombatReaction.Hook, context: EffectContext, result: Variant = null) -> void:
	if reactions.is_empty() and statuses.is_empty(): return
	if reaction_depth >= 16:
		push_error("Combat reaction depth exceeded")
		return
	reaction_depth += 1
	var listeners := reactions.duplicate()
	for status in ordered_statuses():
		for behavior in status.definition.behaviors:
			if status not in statuses: break
			behavior.react(hook, context, status, id, result)
	for reaction in listeners:
		reaction.react(hook, context, result)
	reaction_depth -= 1


func clear_temporary() -> void:
	clear_actions()
	statuses.clear()
	_stats_changed()


func clear_actions() -> void:
	pending = null
	action = null
	delays.clear()


## Restore instances without firing application hooks or refreshing timers.
func restore_statuses(instances: Array[StatusInstance]) -> void:
	statuses.assign(instances)
	status_sequence = 0
	for status in statuses:
		status_sequence = maxi(status_sequence,status.order)
	_stats_changed()


func can_pay(skill: SkillDefinition) -> bool:
	if unlimited_resources:
		return true
	return skill.energy_cost >= 0 and skill.adrenaline_cost >= 0 and energy >= skill.energy_cost and adrenaline >= skill.adrenaline_cost


func pay(skill: SkillDefinition) -> bool:
	if unlimited_resources:
		return true
	if not can_pay(skill):
		return false
	energy -= skill.energy_cost
	adrenaline -= skill.adrenaline_cost
	return true


func advance() -> void:
	energy = minf(max_energy, energy + stats.get_value(Stat.ENERGY_REGEN) / BattleState.HZ)
	loadout.advance_cooldowns(stats.get_value(Stat.RECHARGE_RATE))
	for i in range(delays.size() - 1, -1, -1):
		delays[i].remaining -= 1
		if delays[i].remaining <= 0:
			delays.remove_at(i)


func end_action(completed: bool, activation: ActiveAction = action) -> void:
	if not no_cooldowns:
		activation.slot.start_cooldown()
	if completed and activation.aftercast_ticks > 0:
		delays.append(AftercastState.new(activation.aftercast_ticks))
	if action == activation:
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
	return stats.activation_time(skill)
