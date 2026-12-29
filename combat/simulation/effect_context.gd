class_name EffectContext
extends RefCounted

var _passive: ProfessionDefinition.Passive
var action: ActiveAction
var battle: BattleContext
var dispatcher := ReactionDispatcher.new()
var trigger_result: Variant
var trigger_status: StatusInstance
var _reaction_owner_id := -1
var _direct := false
var damage := 0
class HealthChange:
	var before: int
	var after: int
	var maximum: int
	var source_id: int
	var amount: int
	var kind: StringName
	var status: StatusInstance

	func lethal() -> bool:
		return before > 0 and after == 0

var event_amount := 0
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

func actor() -> CombatantState:
	return _actor
var last_hit: HitResult
var _tick: int
var _actor: CombatantState
var _target: CombatantState
var _skill: SkillDefinition
var _events: Array[BattleEvent]

func _init(tick: int, actor: CombatantState, target: CombatantState, skill: SkillDefinition, events: Array[BattleEvent], activation: ActiveAction = null) -> void:
	action = activation
	battle = actor.battle
	_direct = activation != null
	_tick = tick
	_actor = actor
	_target = target
	_skill = skill
	_events = events

func _record(kind: StringName) -> BattleEvent:
	var event := BattleEvent.new(_tick, _actor.id, _target.id, _skill.title if _skill else "", kind, _skill.id if _skill else &"")
	if action:
		event.anchor_id = action.target_id
		event.activation_id = action.activation_id
		event.binding_id = action.binding_id
	event.reaction_owner_id = _reaction_owner_id
	if trigger_status:
		event.application_owner_id = _reaction_owner_id
		event.origin = BattleEvent.Origin.STATUS
		event.emitter_id = trigger_status.definition.id
		event.application_version = trigger_status.version
		event.status_id = trigger_status.definition.id
		event.status_title = trigger_status.definition.title
		event.skill = trigger_status.definition.title
		event.skill_id = trigger_status.definition.id
		event.source_skill_id = trigger_status.skill_id
	if _passive:
		event.passive = true
		event.origin = BattleEvent.Origin.PASSIVE
		event.emitter_id = _passive.id
		event.skill = _passive.title
		event.skill_id = _passive.id
	_events.append(event)
	return event

func target() -> CombatantState:
	return _target

func tags() -> Array[StringName]:
	if action: return action.tags
	if _skill: return _skill.gameplay_tags()
	return []

func modifier(stat: EmpowermentModifier.Stat, amount: float, dynamic := false) -> int:
	if _direct:
		amount = action.modifiers.apply(stat,action.modifiers.apply(EmpowermentModifier.Stat.OUTPUT,amount))
	return ScalableParameter.to_integer(amount,dynamic)

func modifies_damage() -> bool:
	return _direct and action.modifiers.affects(EmpowermentModifier.Stat.DAMAGE)

func penetration() -> float:
	return clampf(action.modifiers.apply(EmpowermentModifier.Stat.PENETRATION,0),0,1) if _direct else 0.0

func linked(result: Variant, self_target := false) -> EffectContext:
	var child := EffectContext.new(_tick,_actor,_actor if self_target else _target,_skill,_events,action)
	child.dispatcher = dispatcher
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

## A scheduled tick can use the holder as execution context without an event actor.
## For other removals the actor is the unit consuming or cleansing the status.
func event_actor(result: Variant) -> CombatantState:
	if result is HealthChange and result.source_id < 0: return null
	if result is StatusInstance and result.end_reason == StatusInstance.EndReason.EXPIRED and result.source_id < 0: return null
	return _actor

func _role(role: TriggeredReaction.Role, owner: CombatantState, stack: StatusInstance, result: Variant) -> CombatantState:
	match role:
		TriggeredReaction.Role.ACTOR: return event_actor(result)
		TriggeredReaction.Role.TARGET: return _target
		TriggeredReaction.Role.ORIGINAL_TARGET:
			return battle.unit(action.target_id) if battle and action else _target
		TriggeredReaction.Role.STATUS_SOURCE:
			if not stack: return null
			if stack.source_id == owner.id: return owner
			return battle.unit(stack.source_id) if battle else null
	return owner

func _event_amount(result: Variant) -> int:
	if result is HitResult: return result.blocked if result.chance_block else result.amount
	if result is HealthChange: return result.amount
	return 0

func _reaction_origin(stack: StatusInstance, result: Variant) -> StatusInstance:
	if stack: return stack
	if result is StatusApplicationResult: return result.instance
	if result is HealthChange: return result.status
	return result as StatusInstance

func condition_roles(owner: CombatantState, stack: StatusInstance, result: Variant) -> Dictionary:
	var origin := _reaction_origin(stack,result)
	var roles := {}
	for role in TriggeredReaction.Role.values():
		roles[role] = _role(role,owner,origin,result)
	return roles

func payload(rule: TriggeredReaction, owner: CombatantState, stack: StatusInstance, result: Variant) -> EffectContext:
	var origin := _reaction_origin(stack,result)
	var actor := _role(rule.source,owner,origin,result)
	var recipient := _role(rule.recipient,owner,origin,result)
	if not actor or actor.health <= 0 or not recipient or recipient.health <= 0: return null
	var child := EffectContext.new(_tick,actor,recipient,null,_events,action)
	child._direct = false
	child.dispatcher = dispatcher
	child.trigger_result = result
	child.event_amount = _event_amount(result)
	child.trigger_status = stack
	child._reaction_owner_id = owner.id
	if not stack: child._passive = owner.loadout.passive
	return child

func consumed(grant: EmpowermentState) -> void:
	var event := _record(BattleEvent.CONSUME)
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
		_record(BattleEvent.PASSIVE).detail = "+%.1f energy" % (_target.energy - before)

func advance_other_cooldowns(origin: StatusInstance, seconds: int) -> void:
	var count := 0
	for slot in _actor.loadout.slots:
		if slot.is_ready(): continue
		if origin.binding_id:
			if slot.binding_id == origin.binding_id: continue
		elif slot.definition.id == (origin.skill_id if origin.skill_id else origin.definition.id): continue
		slot.advance_cooldown(seconds * BattleState.HZ)
		count += 1
	if count:
		_record(BattleEvent.PASSIVE).detail = "Advanced %d cooldown(s) by %ds" % [count, seconds]

func actor_id() -> int:
	return _actor.id

func target_id() -> int:
	return _target.id

func participants_alive() -> bool:
	return _actor.health > 0 and _target.health > 0

func target_alive() -> bool:
	return _target.health > 0

func has_status(status: StringName) -> bool:
	return _target.has_status(status)

func empowered() -> bool:
	return action != null and not action.modifiers.matches.is_empty()

func opposed() -> bool:
	return _actor.hostile != _target.hostile

## Pay the full stack cost or leave the target unchanged. Newer stacks go first.
func consume_stacks(data: StatusDefinition, count: int) -> bool:
	if not data or data.category != StatusDefinition.Category.AILMENT or count < 1: return false
	var selected := _target.status_index.matching(data.id)
	if selected.size() < count: return false
	selected.reverse()
	selected.resize(count)
	for stack in selected:
		_target.remove_instance(stack,StatusInstance.EndReason.CONSUMED)
	var event := _record(BattleEvent.STACKS_CONSUMED)
	event.status_id = data.id
	event.status_title = data.title
	event.amount = count
	for stack in selected:
		status_ended(_target,stack)
	return true

func retime(stack: StatusInstance, ticks: int) -> void:
	stack.remaining = mini(ticks,stack.duration_ticks + 2147483647)
	stack.extension_ticks = maxi(0,stack.remaining - stack.duration_ticks)
	var event := _record(BattleEvent.STATUS)
	event.status_id = stack.definition.id
	event.status_title = stack.definition.title
	event.detail = "%s (%.2fs remaining)" % [stack.definition.title,float(stack.remaining)/BattleState.HZ]

func spend_stack(stack: StatusInstance) -> void:
	if not _target.remove_instance(stack,StatusInstance.EndReason.CONSUMED): return
	_record_spent(stack)
	status_ended(_target,stack)

func _record_spent(stack: StatusInstance) -> void:
	var event := _record(BattleEvent.STACKS_CONSUMED)
	event.status_id = stack.definition.id
	event.status_title = stack.definition.title
	event.amount = 1

func _current_application(stack: StatusInstance, version: int) -> bool:
	return stack.version == version and _target.status_index.contains(stack)

func apply_status(status: StatusDefinition, amount: float = 0, seconds := -1.0, copy: StatusInstance = null, dynamic := false, replacing: StatusInstance = null) -> StatusApplicationResult:
	if not status or not is_finite(amount) or (copy and copy.timed and copy.remaining <= 0): return StatusApplicationResult.new()
	if amount > 0 and not copy:
		amount = modifier(EmpowermentModifier.Stat.POTENCY,amount,dynamic)
	var result := _target.apply_status(status, _actor.id, int(amount), seconds,copy != null,replacing)
	if replacing:
		if not result.applied: return result
		_record_spent(replacing)
	var kind := status.application_kind()
	if result.applied:
		if copy:
			result.instance.duration_ticks = copy.duration_ticks
			result.instance.extension_ticks = copy.extension_ticks
			result.instance.remaining = copy.remaining
			result.instance.elapsed = copy.elapsed
		if result.outcome != StatusApplicationResult.Outcome.MERGED:
			result.instance.skill_id = _skill.id if _skill else (_passive.id if _passive else &"")
			if trigger_status: result.instance.skill_id = trigger_status.skill_id
			if action:
				result.instance.activation_id = action.activation_id
				if _direct: result.instance.binding_id = action.binding_id
		if result.instance is EmpowermentState:
			kind = BattleEvent.REFRESH if result.refreshed else BattleEvent.GRANT
	var event := _record(kind)
	event.status_id = status.id
	event.status_title = status.title
	if result.applied:
		event.application_version = result.instance.version
		event.application_owner_id = _target.id
	event.applied = result.applied
	event.refreshed = result.refreshed
	if kind == BattleEvent.STATUS: event.detail = status.title
	match status.amount_mode:
		StatusDefinition.Amount.POTENCY: event.amount = result.instance.potency if result.applied else amount
		StatusDefinition.Amount.STACK_COUNT:
			event.amount = _target.status_index.count(status.id)
	if not result.applied: return result
	if replacing: status_ended(_target,replacing)
	if result.replaced_stance:
		status_ended(_target,result.replaced_stance)
		_target.notify(CombatReaction.Hook.STANCE_ENDED,self,result.replaced_stance)
	# Synchronous reactions can remove or refresh the incoming instance.
	if (replacing or result.replaced_stance) and not _current_application(result.instance,event.application_version): return result
	if status.stuns:
		interrupt()
		if not _current_application(result.instance,event.application_version): return result
	dispatcher.dispatch(CombatReaction.Hook.STATUS_APPLIED,self,result,_actor,_target)
	if status.category not in [StatusDefinition.Category.BUFF,StatusDefinition.Category.STANCE]: return result
	if not _current_application(result.instance,event.application_version): return result
	if status.category == StatusDefinition.Category.BUFF:
		_actor.notify(CombatReaction.Hook.BUFF_APPLIED, self, result)
	elif not result.refreshed:
		_actor.notify(CombatReaction.Hook.STANCE_STARTED, self, result)
	return result

func heal(amount: float, status: StatusInstance = null, dynamic := false) -> void:
	if not target_alive(): return
	var change := _commit_health(modifier(EmpowermentModifier.Stat.HEALING,amount,dynamic),_actor.id,BattleEvent.HEAL)
	var restored := change.amount
	if _direct: action.result.heal(_target.id,restored)
	var event := _record(BattleEvent.HEAL)
	event.amount = restored
	if status:
		event.origin = BattleEvent.Origin.STATUS
		event.emitter_id = status.definition.id
		event.application_version = status.version
		event.application_owner_id = _target.id
		event.skill = status.definition.title
		event.skill_id = status.definition.id
		event.status_id = status.definition.id
		event.status_title = status.definition.title
	if restored:
		_target.notify(CombatReaction.Hook.HEALTH_CROSSING,self,change)

func heal_actor(amount: int, status: StatusInstance = null) -> void:
	linked(trigger_result,true).heal(amount,status)

func restore_energy(amount: int) -> void:
	_actor.energy = clampf(_actor.energy + amount, 0, _actor.max_energy)

func attack_value() -> float:
	return _actor.stats.attack_value()

## Convenience operations delegate to the same lifecycle; no special state.
func guard(amount: int) -> void:
	apply_status(preload("res://content/statuses/guard.tres"), amount)

func protect(reduction: int, duration: float) -> void:
	apply_status(preload("res://content/statuses/aegis.tres"), reduction, duration)

func poison(amount: int, seconds: int) -> void:
	apply_status(preload("res://content/statuses/poison.tres"), amount, seconds)

func status_ended(holder: CombatantState, status: StatusInstance) -> void:
	if status.end_notified or status.end_reason not in TriggeredReaction.END_REASONS: return
	status.end_notified = true
	holder.notify(CombatReaction.Hook.STATUS_ENDED,self,status)

# Mitigation and Mark consumption must update stats before the hit commits.
# Their reactions may start another hit, so detach the queue before notifying.
var _hit_removals: Array[StatusInstance] = []

func remove_status(status: StatusInstance, reason := StatusInstance.EndReason.CONSUMED) -> void:
	if not _target.remove_instance(status,reason): return
	if reason == StatusInstance.EndReason.DEPLETED:
		_hit_removals.append(status)
	else:
		status_ended(_target,status)

func _flush_hit_removals() -> void:
	if _hit_removals.is_empty(): return
	var ended := _hit_removals
	_hit_removals = []
	for stack in ended: status_ended(_target,stack)

func cleanse(count: int, category := StatusDefinition.Category.AILMENT) -> StatusRemovalResult:
	var result := StatusRemovalResult.new()
	result.category = category
	var candidates := _target.in_category(category)
	candidates.reverse()
	for status in candidates:
		if result.removed.size() == count: break
		if not _target.status_index.contains(status): continue
		_target.remove_instance(status,StatusInstance.EndReason.CLEANSED)
		result.removed.append(status)
		status_ended(_target,status)
	if not result.removed.is_empty():
		var event := _record(BattleEvent.CLEANSE)
		event.amount = result.removed.size()
		event.category = category
	return result

const HitResolver = preload("res://combat/simulation/hit_resolver.gd")

func hit(base: float, bonus: float, removed: StringName, dynamic := false) -> HitResult:
	var result := HitResult.new()
	result.prior_counts = _target.status_index.counts()
	result.base = modifier(EmpowermentModifier.Stat.DAMAGE,base,dynamic)
	result.bonus = modifier(EmpowermentModifier.Stat.DAMAGE,base + bonus,dynamic) - result.base if bonus else 0
	last_hit = result
	dispatcher.dispatch(CombatReaction.Hook.HIT_ATTEMPT,self,result,_actor,_target)
	if not participants_alive():
		result.landed = false
		return result
	var chance := _actor.stats.get_value(CombatStat.Type.HIT_CHANCE)
	if result.landed and chance < 1.0 and _actor.hit_rng.randf() >= chance:
		result.landed = false
		result.missed = true
	HitResolver.resolve(self, _target, result)
	if not participants_alive():
		_flush_hit_removals()
		result.landed = false
		result.amount = 0
		return result
	var event := _record(BattleEvent.HIT)
	if result.landed and not removed.is_empty():
		for stack in _target.status_index.matching(removed):
			if _target.remove_instance(stack,StatusInstance.EndReason.CONSUMED):
				_hit_removals.append(stack)
		event.detail = removed
	var change := _commit_health(result.amount,_actor.id,event.kind)
	result.overkill = result.amount - change.amount
	result.amount = change.amount
	result.lethal = change.lethal()
	event.capture_hit(result)
	if _direct: action.result.hit(_target.id,result)
	damage += result.amount
	_flush_hit_removals()
	if result.chance_block:
		_target.notify(CombatReaction.Hook.BLOCK,self,result)
	_damage_events(change)
	dispatcher.dispatch(CombatReaction.Hook.HIT_RESOLVED,self,result,_actor,_target)
	_finish_loss(change)
	return result

func after_hit(result: HitResult) -> void:
	if result.landed and _actor.health > 0 and target_alive():
		dispatcher.dispatch(CombatReaction.Hook.AFTER_HIT,self,result,_actor,_target)

## Damage without a hit roll, mitigation, on-hit effects or weapon adrenaline.
func indirect_damage(amount: int) -> void:
	if not target_alive(): return
	var event := _record(BattleEvent.INDIRECT_DAMAGE)
	if trigger_status:
		event.status_icon = trigger_status.definition.icon
		event.status_tint = trigger_status.definition.tint
	var change := _commit_health(amount,_actor.id,event.kind)
	event.amount = change.amount
	event.lethal = change.lethal()
	_damage_events(change)
	_finish_loss(change)

func periodic_hit(status: StatusInstance, amount := -1) -> void:
	var event := BattleEvent.new(_tick, status.source_id, _target.id, status.definition.title, BattleEvent.PERIODIC_DAMAGE, status.definition.id)
	# The last tick can remove the status before the view consumes this event.
	event.status_icon = status.definition.icon
	event.status_tint = status.definition.tint
	event.origin = BattleEvent.Origin.STATUS
	event.emitter_id = status.definition.id
	event.application_version = status.version
	event.application_owner_id = _target.id
	event.source_skill_id = status.skill_id
	event.activation_id = status.activation_id
	event.binding_id = status.binding_id
	event.status_id = status.definition.id
	event.status_title = status.definition.title
	var change := _commit_health(status.potency if amount < 0 else amount,status.source_id,event.kind)
	change.status = status
	event.amount = change.amount
	event.lethal = change.lethal()
	_events.append(event)
	_damage_events(change)
	if status.definition.category == StatusDefinition.Category.AILMENT:
		dispatcher.dispatch(CombatReaction.Hook.AILMENT_TICK,self,change,_target,_actor if status.source_id >= 0 else null)
	_finish_loss(change)

## Commit once, after every effect that may change capacity. Callbacks receive
## the original transition even if a nested reaction changes health again.
func _commit_health(requested: int, source: int, kind: StringName) -> HealthChange:
	var change := HealthChange.new()
	change.before = _target.health
	change.maximum = _target.max_health
	change.kind = kind
	change.source_id = source
	if kind == BattleEvent.HEAL:
		change.amount = clampi(requested,0,change.maximum - change.before)
		_target.health += change.amount
	else:
		change.amount = 0 if _target.invincible else clampi(requested,0,change.before)
		_target.health -= change.amount
	change.after = _target.health
	return change

func _finish_loss(change: HealthChange) -> void:
	if not change.lethal(): return
	_target.clear_temporary()
	if change.status:
		var data := change.status.definition
		_events.append(BattleEvent.new(_tick,change.source_id,_target.id,data.title,BattleEvent.DEFEAT,data.id))
	else:
		_record(BattleEvent.DEFEAT)

func _damage_events(change: HealthChange) -> void:
	if not change.amount: return
	_target.notify(CombatReaction.Hook.DAMAGE_TAKEN,self,change)
	if change.lethal():
		if change.source_id >= 0: _actor.notify(CombatReaction.Hook.KILL,self,change)
	elif target_alive():
		_target.notify(CombatReaction.Hook.HEALTH_CROSSING,self,change)

func interrupt() -> bool:
	if _target.action == null or _target.action.due <= _tick: return false
	var interrupted := _target.action
	var event := _record(BattleEvent.INTERRUPT)
	event.detail = interrupted.skill.title
	event.interrupted_id = interrupted.activation_id
	interrupted.result.phase = ActionResult.Phase.INTERRUPTED
	_target.end_action(false)
	if _actor.hostile != _target.hostile:
		_actor.notify(CombatReaction.Hook.INTERRUPTED_ENEMY, self,interrupted)
	return true
