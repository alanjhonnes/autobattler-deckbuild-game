class_name EffectContext
extends "res://combat/simulation/combat_event_context.gd"

## Public API for skill effects. Resolvers borrow this context during a synchronous call.
const StatusResolver = preload("res://combat/simulation/status_resolver.gd")
const HealthResolver = preload("res://combat/simulation/health_resolver.gd")

var original_target: CombatantState
var consumed_count := 0
var damage := 0
var last_hit: HitResult
var last_health_event: BattleEvent
## Captured only for dynamic on-hit branches, scoped to one hit and recipient.
var strike_values := {}

func snapshot_effects(effects: Array[SkillEffect]) -> void:
	for effect in effects:
		for formula in effect.formulas():
			for term in formula.terms:
				strike_values[term.value] = term.value.read(_actor,_target,self)
		if effect is ConditionalEffect and effect.condition:
			effect.condition.snapshot(self)
		if effect is ConditionalEffect: snapshot_effects(effect.effects)

func modifier(stat: EmpowermentModifier.Stat, amount: float, dynamic := false) -> int:
	if _direct:
		amount = action.modifiers.apply(stat,action.modifiers.apply(EmpowermentModifier.Stat.OUTPUT,amount))
	return ScalableParameter.to_integer(amount,dynamic)

func modifies_damage() -> bool:
	return _direct and action.modifiers.affects(EmpowermentModifier.Stat.DAMAGE)

func penetration() -> float:
	return clampf(action.modifiers.apply(EmpowermentModifier.Stat.PENETRATION,0),0,1) if _direct else 0.0

func linked(result: Variant, self_target := false) -> EffectContext:
	var child := EffectContext.new(_tick,_actor,_actor if self_target else _target,_skill,_events,action,dispatcher)
	child.original_target = original_target
	child.consumed_count = consumed_count
	child.trigger_result = result
	child.event_amount = event_amount
	child._direct = _direct
	child.trigger_status = trigger_status
	child._passive = _passive
	child._reaction_owner_id = _reaction_owner_id
	return child

func reaction_child(result: Variant) -> EffectContext:
	var child := linked(result)
	child._direct = false
	child.damage = damage
	child.last_hit = result if result is HitResult else last_hit
	child.event_amount = _event_amount(result)
	return child

func payload(rule: TriggeredReaction, owner: CombatantState, stack: StatusInstance, result: Variant) -> EffectContext:
	var origin := _reaction_origin(stack,result)
	var actor := _role(rule.source,owner,origin,result)
	var recipient := _role(rule.recipient,owner,origin,result)
	if not actor or actor.health <= 0 or not recipient or recipient.health <= 0: return null
	var child := EffectContext.new(_tick,actor,recipient,null,_events,action,dispatcher)
	child._direct = false
	child.trigger_result = result
	child.event_amount = _event_amount(result)
	child.trigger_status = stack
	child._reaction_owner_id = owner.id
	if not stack: child._passive = owner.loadout.passive
	return child

func consumed(grant: EmpowermentState) -> void:
	var event := record(BattleEvent.CONSUME)
	event.origin = BattleEvent.Origin.EMPOWERMENT
	event.application_version = grant.version
	event.application_owner_id = _actor.id
	event.emitter_id = grant.definition.id
	event.status_id = grant.definition.id
	event.status_title = grant.definition.title
	event.source_skill_id = grant.skill_id
	event.origin_id = grant.source_id
	event.amount = grant.uses
	_actor.notify(CombatReaction.Hook.EMPOWERMENT_CONSUMED,self,grant)

func target_status_value(identity: StringName) -> int:
	return _target.status_value(identity)

func cursed_enemy() -> bool:
	return _actor.hostile != _target.hostile and not _target.in_category(StatusDefinition.Category.CURSE).is_empty()

func gain_energy(amount: int) -> void:
	var before := _target.energy
	_target.energy = clampf(before+amount,0,_target.max_energy)
	if _target.energy > before:
		record(BattleEvent.PASSIVE).detail = "+%.1f energy" % (_target.energy - before)

func advance_other_cooldowns(origin: StatusInstance, seconds: int) -> void:
	var count := 0
	for slot in _actor.loadout.slots:
		if slot.is_ready(): continue
		if slot.binding_id == origin.binding_id: continue
		slot.advance_cooldown(seconds * BattleState.HZ)
		count += 1
	if count:
		record(BattleEvent.PASSIVE).detail = "Advanced %d cooldown(s) by %ds" % [count, seconds]

func has_status(status: StringName) -> bool:
	return _target.has_status(status)

func empowered() -> bool:
	return action != null and not action.modifiers.matches.is_empty()

## Pay the full stack cost or leave the target unchanged. Newer stacks go first.
func consume_stacks(data: StatusDefinition, count: int) -> bool:
	return StatusResolver.consume_stacks(self,data,count)

func retime(stack: StatusInstance, ticks: int) -> void:
	StatusResolver.retime(self,stack,ticks)

func status_spent(stack: StatusInstance) -> void:
	StatusResolver.status_spent(self,stack)

func spend_stack(stack: StatusInstance) -> void:
	StatusResolver.spend_stack(self,stack)

func apply_status(status: StatusDefinition, amount: float = 0, seconds := -1.0, copy: StatusInstance = null, dynamic := false, replacing: StatusInstance = null, overrides := -1) -> StatusApplicationResult:
	return StatusResolver.apply_status(self,status,amount,seconds,copy,dynamic,replacing,overrides)

func status_ended(holder: CombatantState, status: StatusInstance) -> void:
	StatusResolver.status_ended(self,holder,status)

func cleanse(count: int, category := StatusDefinition.Category.AILMENT, required_types: Array[StringName] = []) -> StatusRemovalResult:
	return StatusResolver.cleanse(self,count,category,required_types)

# Mitigation and Mark consumption must update stats before the hit commits.
# Their reactions may start another hit, so detach the queue before notifying.
var _hit_removals: Array[StatusInstance] = []

func remove_status(status: StatusInstance, reason := StatusInstance.EndReason.CONSUMED) -> void:
	if not _target.remove_instance(status,reason): return
	if reason == StatusInstance.EndReason.DEPLETED:
		_hit_removals.append(status)
	else:
		status_ended(_target,status)

func consume_on_hit(identity: StringName) -> void:
	for stack in _target.status_index.matching(identity):
		if _target.remove_instance(stack,StatusInstance.EndReason.CONSUMED):
			_hit_removals.append(stack)

func flush_hit_removals() -> void:
	if _hit_removals.is_empty(): return
	var ended := _hit_removals
	_hit_removals = []
	for stack in ended: status_ended(_target,stack)

## Convenience operations delegate to the same lifecycle; no special state.
func guard(amount: int) -> void:
	apply_status(preload("res://content/statuses/guard.tres"), amount)

func protect(reduction: int, duration: float) -> void:
	apply_status(preload("res://content/statuses/aegis.tres"), reduction, duration)

func poison(amount: int, seconds: int) -> void:
	apply_status(preload("res://content/statuses/poison.tres"), amount, seconds)

func heal(amount: float, status: StatusInstance = null, dynamic := false) -> void:
	HealthResolver.heal(self,amount,status,dynamic)

func hit(base: float, bonus: float, removed: StringName, dynamic := false) -> HitResult:
	return HealthResolver.hit(self,base,bonus,removed,dynamic)

func indirect_damage(amount: int) -> int:
	return HealthResolver.indirect_damage(self,amount)

func periodic_hit(status: StatusInstance, amount := -1, weights: Dictionary[int, int] = {}) -> void:
	HealthResolver.periodic_hit(self,status,amount,weights)

func heal_actor(amount: int, status: StatusInstance = null) -> void:
	var recipient := linked(trigger_result,true)
	recipient.heal(amount,status)
	# A multi-target attack can return health from a secondary victim.
	if recipient.last_health_event: recipient.last_health_event.transfer_source = _target.id

func restore_energy(amount: int) -> void:
	_actor.energy = clampf(_actor.energy + amount, 0, _actor.max_energy)

func attack_value() -> float:
	return _actor.stats.attack_value()

func after_hit(result: HitResult) -> void:
	if result.landed and _actor.health > 0:
		dispatcher.dispatch(CombatReaction.Hook.AFTER_HIT,self,result,_actor,_target)

func interrupt() -> bool:
	if _target.action == null or _target.action.due <= _tick: return false
	var interrupted := _target.action
	var event := record(BattleEvent.INTERRUPT)
	event.detail = interrupted.skill.title
	event.interrupted_id = interrupted.activation_id
	interrupted.result.phase = ActionResult.Phase.INTERRUPTED
	_target.end_action(false)
	if _actor.hostile != _target.hostile:
		_actor.notify(CombatReaction.Hook.INTERRUPTED_ENEMY, self,interrupted)
	return true
