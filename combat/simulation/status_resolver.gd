extends RefCounted

## Apply and remove statuses, preserving notification order across nested reactions.
## Pay the full stack cost or leave the target unchanged. Newer stacks go first.
static func consume_stacks(ctx: EffectContext, data: StatusDefinition, count: int) -> bool:
	if not data or data.category != StatusDefinition.Category.AILMENT or count < 1: return false
	var selected := ctx.target().status_index.matching(data.id)
	if selected.size() < count: return false
	selected.reverse()
	selected.resize(count)
	for stack in selected:
		ctx.target().remove_instance(stack,StatusInstance.EndReason.CONSUMED)
	var event := ctx.record(BattleEvent.STACKS_CONSUMED)
	event.status_id = data.id
	event.status_title = data.title
	event.amount = count
	for stack in selected:
		status_ended(ctx,ctx.target(),stack)
	return true

static func retime(ctx: EffectContext, stack: StatusInstance, ticks: int) -> void:
	stack.remaining = mini(ticks,stack.duration_ticks + 2147483647)
	stack.extension_ticks = maxi(0,stack.remaining - stack.duration_ticks)
	var event := ctx.record(BattleEvent.STATUS)
	event.status_id = stack.definition.id
	event.status_title = stack.definition.title
	event.detail = "%s (%.2fs remaining)" % [stack.definition.title,float(stack.remaining)/BattleState.HZ]

static func spend_stack(ctx: EffectContext, stack: StatusInstance) -> void:
	if not ctx.target().remove_instance(stack,StatusInstance.EndReason.CONSUMED): return
	_record_spent(ctx,stack)
	status_ended(ctx,ctx.target(),stack)

static func _record_spent(ctx: EffectContext, stack: StatusInstance) -> void:
	var event := ctx.record(BattleEvent.STACKS_CONSUMED)
	event.status_id = stack.definition.id
	event.status_title = stack.definition.title
	event.amount = 1

static func _current_application(ctx: EffectContext, stack: StatusInstance, version: int) -> bool:
	return stack.version == version and ctx.target().status_index.contains(stack)

static func apply_status(ctx: EffectContext, status: StatusDefinition, amount: float = 0, seconds := -1.0, copy: StatusInstance = null, dynamic := false, replacing: StatusInstance = null, overrides := -1) -> StatusApplicationResult:
	if not status or not is_finite(amount) or (copy and copy.timed and copy.remaining <= 0): return StatusApplicationResult.new()
	if amount > 0 and not copy:
		amount = ctx.modifier(EmpowermentModifier.Stat.POTENCY,amount,dynamic)
		if ctx.modifies_damage() and status.behaviors.any(func(b): return b is PeriodicDamageBehavior):
			amount = roundi(ctx.action.modifiers.apply(EmpowermentModifier.Stat.DAMAGE,amount))
	if status.category == StatusDefinition.Category.CURSE and ctx.direct_action():
		if seconds < 0: seconds = status.duration
		seconds = ctx.action.modifiers.apply(EmpowermentModifier.Stat.CURSE_DURATION,seconds)
	var result := ctx.target().apply_status(status, ctx.actor().id, int(amount), seconds,copy != null,replacing)
	if replacing:
		if not result.applied: return result
		_record_spent(ctx,replacing)
	var kind := status.application_kind()
	if result.applied:
		if copy:
			result.instance.duration_ticks = copy.duration_ticks
			result.instance.extension_ticks = copy.extension_ticks
			result.instance.remaining = copy.remaining
			result.instance.elapsed = copy.elapsed
		if result.outcome != StatusApplicationResult.Outcome.MERGED:
			ctx.stamp_status(result.instance,overrides)
		if result.instance is EmpowermentState:
			kind = BattleEvent.REFRESH if result.refreshed else BattleEvent.GRANT
	var event := ctx.record(kind)
	event.status_id = status.id
	event.status_title = status.title
	if result.applied:
		event.application_version = result.instance.version
		event.application_owner_id = ctx.target().id
	event.applied = result.applied
	event.refreshed = result.refreshed
	if kind == BattleEvent.STATUS: event.detail = status.title
	match status.amount_mode:
		StatusDefinition.Amount.POTENCY: event.amount = result.instance.potency if result.applied else amount
		StatusDefinition.Amount.STACK_COUNT:
			event.amount = ctx.target().status_index.count(status.id)
	if not result.applied: return result
	# Commit the new effect before notifying listeners of the displaced one.
	var slot := result.instance.weapon_slot()
	if slot:
		for old in ctx.target().statuses.duplicate():
			if old != result.instance and old.weapon_slot() == slot:
				ctx.target().remove_instance(old,StatusInstance.EndReason.REPLACED)
				status_ended(ctx,ctx.target(),old)
				if not _current_application(ctx,result.instance,event.application_version): return result
	if replacing: status_ended(ctx,ctx.target(),replacing)
	if result.replaced_stance:
		status_ended(ctx,ctx.target(),result.replaced_stance)
		ctx.target().notify(CombatReaction.Hook.STANCE_ENDED,ctx,result.replaced_stance)
	# Synchronous reactions can remove or refresh the incoming instance.
	if (replacing or result.replaced_stance) and not _current_application(ctx,result.instance,event.application_version): return result
	if status.stuns:
		ctx.interrupt()
		if not _current_application(ctx,result.instance,event.application_version): return result
	ctx.dispatcher.dispatch(CombatReaction.Hook.STATUS_APPLIED,ctx,result,ctx.actor(),ctx.target())
	if status.category not in [StatusDefinition.Category.BUFF,StatusDefinition.Category.STANCE]: return result
	if not _current_application(ctx,result.instance,event.application_version): return result
	if status.category == StatusDefinition.Category.BUFF:
		ctx.actor().notify(CombatReaction.Hook.BUFF_APPLIED, ctx, result)
	elif not result.refreshed:
		ctx.actor().notify(CombatReaction.Hook.STANCE_STARTED, ctx, result)
	return result

static func status_ended(ctx: EffectContext, holder: CombatantState, status: StatusInstance) -> void:
	if status.end_notified or status.end_reason not in TriggeredReaction.END_REASONS: return
	status.end_notified = true
	holder.notify(CombatReaction.Hook.STATUS_ENDED,ctx,status)

static func cleanse(ctx: EffectContext, count: int, category := StatusDefinition.Category.AILMENT, required_types: Array[StringName] = []) -> StatusRemovalResult:
	var result := StatusRemovalResult.new()
	result.category = category
	var candidates := ctx.target().in_category(category)
	candidates.reverse()
	for status in candidates:
		if result.removed.size() == count: break
		if not GameplayTag.matches(status.carried_types,required_types,[]): continue
		if not ctx.target().status_index.contains(status): continue
		ctx.target().remove_instance(status,StatusInstance.EndReason.CLEANSED)
		result.removed.append(status)
		status_ended(ctx,ctx.target(),status)
	if not result.removed.is_empty():
		var event := ctx.record(BattleEvent.CLEANSE)
		event.amount = result.removed.size()
		event.category = category
	return result
