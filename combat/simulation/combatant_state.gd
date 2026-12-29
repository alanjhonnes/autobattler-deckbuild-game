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
var battle: BattleContext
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
var passive_states: Array[ReactionState] = []
var _generation := 0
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
		if not data.ranks.is_empty():
			loadout.passive = data.passive.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ProfessionDefinition.Passive
			SkillDefinition.tune_reactions(loadout.passive.reactions,data.ranks)
		for rule in loadout.passive.reactions: passive_states.append(ReactionState.new(rule))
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

func is_stunned() -> bool:
	for status in statuses:
		if status.definition.stuns: return true
	return false


func in_category(category: StatusDefinition.Category) -> Array[StatusInstance]:
	var result: Array[StatusInstance] = []
	for status in statuses:
		if status.definition.category == category: result.append(status)
	return result


const MAX_INDEPENDENT_STACKS := 512

func can_add_stack(data: StatusDefinition, replacing: StatusInstance = null) -> bool:
	if data.stacking != StatusDefinition.Stacking.INDEPENDENT: return true
	if not data.max_stacks and statuses.size() < MAX_INDEPENDENT_STACKS: return true
	var total := 0
	var matching := 0
	for stack in statuses:
		if stack == replacing or stack.definition.stacking != StatusDefinition.Stacking.INDEPENDENT: continue
		total += 1
		if stack.definition.id == data.id: matching += 1
	return total < MAX_INDEPENDENT_STACKS and (not data.max_stacks or matching < data.max_stacks)

func apply_status(data: StatusDefinition, source: int, potency := 0, seconds := -1.0) -> StatusApplicationResult:
	var result := StatusApplicationResult.new()
	if not data or not data.validate().is_empty() or potency < 0 or not is_finite(seconds) or (seconds < 0 and seconds != -1): return result
	var duration := data.duration if seconds < 0 else seconds
	if data.stuns and duration <= 0: return result
	if data.stacking == StatusDefinition.Stacking.INDEPENDENT:
		if not can_add_stack(data) or (battle and not battle.reserve_stack()): return result
	if data.category == StatusDefinition.Category.STANCE:
		if source != id or duration <= 0: return result
		for stance in in_category(StatusDefinition.Category.STANCE):
			if stance.definition.id != data.id:
				remove_instance(stance,StatusInstance.EndReason.REPLACED)
				result.replaced_stance = stance
			else:
				stance.elapsed = 0
	if data.stacking != StatusDefinition.Stacking.INDEPENDENT:
		for existing in statuses:
			if existing.definition.id == data.id:
				result.instance = existing
				if data.stacking == StatusDefinition.Stacking.UNIQUE: return result
				if (existing is EmpowermentState) != (data is EmpowermentDefinition): return result
				existing.definition = data
				_generation += 1
				existing.version = _generation
				existing.reset_triggers(true)
				existing.source_hero = ""
				existing.skill_id = &""
				existing.binding_id = &""
				existing.activation_id = 0
				if existing is EmpowermentState:
					existing.replenish()
					existing.elapsed = 0
				existing.potency = potency
				existing.source_id = source
				existing.reset_duration(duration)
				_stats_changed()
				result.applied = true
				result.refreshed = true
				return result
	status_sequence += 1
	_generation += 1
	if data is EmpowermentDefinition:
		result.instance = EmpowermentState.new(data,source,potency,duration,status_sequence)
		result.instance.replenish()
	else:
		result.instance = StatusInstance.new(data, source, potency, duration, status_sequence)
	result.instance.version = _generation
	statuses.append(result.instance)
	_stats_changed()
	result.applied = true
	return result


func remove_status(identity: StringName, reason := StatusInstance.EndReason.REMOVED) -> void:
	for status in statuses.duplicate():
		if status.definition.id == identity: remove_instance(status,reason)


func remove_instance(status: StatusInstance, reason := StatusInstance.EndReason.REMOVED) -> void:
	if status not in statuses: return
	status.end_reason = reason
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
	context.dispatcher.dispatch(hook,context,result,self)


func clear_temporary() -> void:
	clear_actions()
	for status in statuses:
		status.end_reason = StatusInstance.EndReason.DEATH if health <= 0 else StatusInstance.EndReason.CLEANUP
	statuses.clear()
	_stats_changed()


func clear_actions() -> void:
	if action and action.result.phase == ActionResult.Phase.ACTIVE:
		action.result.phase = ActionResult.Phase.CANCELLED
	pending = null
	action = null
	delays.clear()


## Restore instances without firing application hooks or refreshing timers.
func restore_statuses(instances: Array[StatusInstance]) -> void:
	statuses.assign(instances)
	status_sequence = 0
	for status in statuses:
		status_sequence = maxi(status_sequence,status.order)
		_generation = maxi(_generation,status.version)
	_stats_changed()


func commit(eligible: ActionEligibility) -> bool:
	if not eligible.allowed(): return false
	if unlimited_resources: return true
	if energy < eligible.energy or adrenaline < eligible.adrenaline: return false
	energy -= eligible.energy
	adrenaline -= eligible.adrenaline
	return true


func advance_triggers() -> void:
	for state in passive_states:
		if state.remaining: state.remaining -= 1
	for stack in statuses:
		for state in stack.triggers:
			if state.remaining: state.remaining -= 1

func advance() -> void:
	energy = minf(max_energy, energy + stats.get_value(Stat.ENERGY_REGEN) / BattleState.HZ)
	loadout.advance_cooldowns(stats.get_value(Stat.RECHARGE_RATE))
	for i in range(delays.size() - 1, -1, -1):
		delays[i].remaining -= 1
		if delays[i].remaining <= 0:
			delays.remove_at(i)


func end_action(completed: bool, activation: ActiveAction = action) -> void:
	if not no_cooldowns:
		activation.slot.start_cooldown(activation.skill.cooldown_parameter.for_caster(self))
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
