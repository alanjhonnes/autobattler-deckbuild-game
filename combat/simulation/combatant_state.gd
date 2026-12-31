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
const Index = preload("res://combat/simulation/status_index.gd")
var status_index := Index.new()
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


func has_status(identity: StringName) -> bool:
	return status_index.count(identity) > 0

func is_stunned() -> bool:
	return status_index.stuns > 0

func in_category(category: StatusDefinition.Category) -> Array[StatusInstance]:
	return status_index.category(category)

const MAX_INDEPENDENT_STACKS := 512

func can_add_stack(data: StatusDefinition, replacing: StatusInstance = null) -> bool:
	if data.stacking != StatusDefinition.Stacking.INDEPENDENT: return true
	var total := status_index.independent
	var matching := status_index.count(data.id)
	if replacing and status_index.contains(replacing) and replacing.definition.stacking == StatusDefinition.Stacking.INDEPENDENT:
		total -= 1
		if replacing.definition.id == data.id: matching -= 1
	return total < MAX_INDEPENDENT_STACKS and (not data.max_stacks or matching < data.max_stacks)

const Stacking = StatusDefinition.Stacking
const Outcome = StatusApplicationResult.Outcome

func apply_status(data: StatusDefinition, source: int, potency := 0, seconds := -1.0, require_slot := false, replacing: StatusInstance = null, origin: EffectContext = null, overrides := -1) -> StatusApplicationResult:
	var result := StatusApplicationResult.new()
	if not data or not data.validate().is_empty() or potency < 0 or not is_finite(seconds) or (seconds < 0 and seconds != -1): return result
	var duration := data.duration if seconds < 0 else seconds
	if replacing:
		if not status_index.contains(replacing) or duration <= 0: return result
		if data.stacking != Stacking.INDEPENDENT or replacing.definition.stacking != Stacking.INDEPENDENT: return result
		if data.category != StatusDefinition.Category.AILMENT or replacing.definition.category != StatusDefinition.Category.AILMENT: return result
		if data.id == replacing.definition.id: return result
		require_slot = true
	if data.merges():
		potency = mini(potency,data.potency_limit())
		duration = data.max_duration if duration == 0 else minf(duration,float(data.duration_limit()) / BattleState.HZ)
	if duration <= 0 and data.requires_timer(): return result
	var current := status_index.first(data.id)
	var rotate := false
	if data.stacking == Stacking.INDEPENDENT:
		rotate = not require_slot and data.at_limit == StatusDefinition.AtLimit.REFRESH_OLDEST and status_index.count(data.id) == data.max_stacks
		if not rotate and not can_add_stack(data,replacing): return result
		if battle and not battle.reserve_stack(): return result
		# Commit both mutations before any consumption listener can take the slot.
		if replacing: _detach(replacing,StatusInstance.EndReason.CONSUMED)
		if not rotate: current = null
	if data.category == StatusDefinition.Category.STANCE:
		if source != id or duration <= 0: return result
		if current: current.elapsed = 0
	if current:
		result.instance = current
		if data.stacking == Stacking.UNIQUE: return result
		if (current is EmpowermentState) != (data is EmpowermentDefinition): return result
		if data.stacking == Stacking.REPLACE_WEAKER:
			if potency < current.potency: return result
			if potency == current.potency and (not current.timed or (duration > 0 and BattleState.ticks(duration) <= current.remaining)): return result
		if data.merges():
			_merge(current,potency,BattleState.ticks(duration))
			current.reset_triggers(true)
			result.outcome = Outcome.MERGED
		else:
			_refresh(current,data,source,potency,duration,rotate,result,origin,overrides)
			result.outcome = Outcome.ROTATED if rotate else Outcome.REFRESHED
		_generation += 1
		current.version = _generation
		result.applied = true
		result.refreshed = true
		return result
	status_sequence += 1
	_generation += 1
	if data is EmpowermentDefinition:
		result.instance = EmpowermentState.new(data,source,potency,duration,status_sequence)
		result.instance.replenish()
	else:
		result.instance = StatusInstance.new(data,source,potency,duration,status_sequence)
	_claim_group(result,origin,overrides)
	_join_periodic_timer(result.instance)
	result.instance.version = _generation
	statuses.append(result.instance)
	status_index.update(result.instance,true)
	# Clamp resource pools once, against the final combination of modifiers.
	_stats_changed(data,replacing.definition if replacing else null)
	result.outcome = Outcome.CREATED
	result.applied = true
	return result

func _merge(stack: StatusInstance, potency: int, ticks: int) -> void:
	# Keep the prepared definition, ownership, elapsed tick phase and application order.
	var data := stack.definition
	if data.stacking == Stacking.EXTEND_DURATION:
		stack.remaining = mini(data.duration_limit(),stack.remaining + ticks)
		stack.extension_ticks = maxi(0,stack.remaining - stack.duration_ticks)
	else:
		stack.potency = mini(data.potency_limit(),stack.potency + potency)
		if stack.timed and (ticks == 0 or ticks > stack.remaining):
			stack.timed = ticks > 0
			stack.remaining = ticks
			stack.duration_ticks = ticks
			stack.extension_ticks = 0
	_stats_changed(data)

func _claim_group(result: StatusApplicationResult, origin: EffectContext, overrides: int) -> void:
	var stack := result.instance
	if origin: origin.stamp_status(stack,overrides)
	var key := stack.group()
	if not key: return
	var previous := status_index.exclusive(key)
	if previous and previous != stack:
		_detach(previous,StatusInstance.EndReason.REPLACED)
		stats.status_changed(previous.definition)
		if stack.definition.category == StatusDefinition.Category.STANCE: result.replaced_stance = previous
		else: result.displaced = previous

func _refresh(stack: StatusInstance, data: StatusDefinition, source: int, potency: int, seconds: float, rotate: bool, result: StatusApplicationResult, origin: EffectContext, overrides: int) -> void:
	if not rotate: status_index.unbind(stack)
	var previous := stack.definition
	if rotate:
		status_index.update(stack,false)
		statuses.erase(stack)
		status_sequence += 1
		stack.order = status_sequence
		stack.elapsed = 0
		_join_periodic_timer(stack)
		statuses.append(stack)
	stack.definition = data
	stack.source_id = source
	stack.source_hero = ""
	stack.skill_id = &""
	stack.source_types = []
	stack.carried_types = []
	stack.binding_id = &""
	stack.activation_id = 0
	if stack is EmpowermentState:
		stack.replenish()
		stack.elapsed = 0
	stack.potency = potency
	stack.reset_duration(seconds)
	stack.reset_triggers(true)
	_claim_group(result,origin,overrides)
	if rotate: status_index.update(stack,true)
	elif previous != data: _rebuild_index()
	else: status_index.bind_group(stack)
	_stats_changed(data,previous)

func _join_periodic_timer(stack: StatusInstance) -> void:
	var data := stack.definition
	if data.category != StatusDefinition.Category.AILMENT or data.stacking != Stacking.INDEPENDENT: return
	stack.paid_through = 0
	var first := status_index.first(data.id)
	if not first: return
	for behavior in data.behaviors:
		if behavior is PeriodicDamageBehavior:
			# Only the tick phase is shared. Each application owns its lifetime.
			stack.elapsed = first.elapsed % behavior.interval_ticks()
			stack.paid_through = stack.elapsed
			return

func remove_status(identity: StringName, reason := StatusInstance.EndReason.REMOVED) -> void:
	for status in status_index.matching(identity): remove_instance(status,reason)


func remove_instance(status: StatusInstance, reason := StatusInstance.EndReason.REMOVED) -> bool:
	if not status_index.contains(status): return false
	_detach(status,reason)
	_stats_changed(status.definition)
	return true

func _detach(status: StatusInstance, reason: StatusInstance.EndReason) -> void:
	status.end_reason = reason
	statuses.erase(status)
	status_index.update(status,false)


func _stats_changed(data: StatusDefinition = null, previous: StatusDefinition = null) -> void:
	if data: stats.status_changed(data,previous)
	else: stats.invalidate()
	# Increasing capacity never grants resources. A lower cap discards only excess.
	health = mini(health, max_health)
	energy = minf(energy, max_energy)
	adrenaline = mini(adrenaline, max_adrenaline)


func ordered_statuses() -> Array[StatusInstance]:
	return status_index.ordered(statuses)

func _rebuild_index() -> void:
	status_index = Index.new()
	for stack in statuses: status_index.update(stack,true)

func notify(hook: CombatReaction.Hook, context: EffectContext, result: Variant = null) -> void:
	context.dispatcher.dispatch(hook,context,result,self)


func clear_temporary() -> void:
	clear_actions()
	for status in statuses:
		status.end_reason = StatusInstance.EndReason.DEATH if health <= 0 else StatusInstance.EndReason.CLEANUP
	statuses.clear()
	_rebuild_index()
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
	_rebuild_index()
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
	if statuses.is_empty(): return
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
	var stack := status_index.first(identity)
	return stack.potency if stack else 0

func status_time(identity: StringName) -> int:
	var stack := status_index.first(identity)
	return stack.remaining if stack else 0

func activation_time(skill: SkillDefinition) -> float:
	return stats.activation_time(skill)
