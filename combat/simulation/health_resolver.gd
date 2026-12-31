extends RefCounted

## Hit, healing and damage transitions share a single commit and defeat path.
const HealthChange = preload("res://combat/simulation/combat_event_context.gd").HealthChange
const HitResolver = preload("res://combat/simulation/hit_resolver.gd")

static func heal(ctx: EffectContext, amount: float, status: StatusInstance = null, dynamic := false) -> void:
	if not ctx.target_alive(): return
	amount *= ctx.target().stats.get_value(CombatStat.Type.HEALING_RECEIVED)
	if not status or status.source_id >= 0:
		amount *= ctx.actor().stats.get_value(CombatStat.Type.HEALING_DEALT)
	var change := _commit_health(ctx,ctx.modifier(EmpowermentModifier.Stat.HEALING,amount,dynamic),ctx.actor().id,BattleEvent.HEAL)
	var restored := change.amount
	var action := ctx.direct_action()
	if action: action.result.heal(ctx.target().id,restored)
	var event := ctx.record(BattleEvent.HEAL)
	ctx.last_health_event = event
	event.amount = restored
	if status:
		event.origin = BattleEvent.Origin.STATUS
		event.emitter_id = status.definition.id
		event.application_version = status.version
		event.application_owner_id = ctx.target().id
		event.skill = status.definition.title
		event.skill_id = status.definition.id
		event.status_id = status.definition.id
		event.status_title = status.definition.title
	if restored:
		ctx.target().notify(CombatReaction.Hook.HEALTH_CROSSING,ctx,change)

static func hit(ctx: EffectContext, base: float, bonus: float, removed: StringName, dynamic := false) -> HitResult:
	var result := HitResult.new()
	var modifier_id: StringName
	result.prior_counts = ctx.target().status_index.counts()
	if ctx.direct_action() and GameplayTag.ATTACK in ctx.tags() and GameplayTag.BASIC not in ctx.tags():
		for stack in ctx.actor().status_index.attack_modifiers:
			if stack.definition.attack_condition.matches(ctx.actor(),ctx.target(),ctx):
				modifier_id = stack.definition.id
				var factor: float = 1.0 + stack.definition.attack_bonus
				var param := stack.definition.attack_bonus_parameter
				if param and param.formula: factor = 1.0 + param.evaluate(ctx) / 100.0
				base *= factor
				bonus *= factor
	var outgoing := ctx.actor().stats.get_value(CombatStat.Type.DIRECT_DAMAGE_DEALT)
	base *= outgoing
	bonus *= outgoing
	result.base = ctx.modifier(EmpowermentModifier.Stat.DAMAGE,base,dynamic)
	result.bonus = ctx.modifier(EmpowermentModifier.Stat.DAMAGE,base + bonus,dynamic) - result.base if bonus else 0
	ctx.last_hit = result
	ctx.dispatcher.dispatch(CombatReaction.Hook.HIT_ATTEMPT,ctx,result,ctx.actor(),ctx.target())
	if not ctx.participants_alive():
		result.landed = false
		return result
	var chance := ctx.actor().stats.get_value(CombatStat.Type.HIT_CHANCE)
	if result.landed and chance < 1.0 and ctx.actor().hit_rng.randf() >= chance:
		result.landed = false
		result.missed = true
	HitResolver.resolve(ctx, ctx.target(), result)
	if not ctx.participants_alive():
		ctx.flush_hit_removals()
		result.landed = false
		result.amount = 0
		return result
	var event := ctx.record(BattleEvent.HIT)
	# Snapshot damage before a consuming hit removes its own bonus.
	result.amount = roundi(result.amount * ctx.target().stats.get_value(CombatStat.Type.HIT_DAMAGE_TAKEN))
	if result.landed and not removed.is_empty():
		ctx.consume_on_hit(removed)
		event.detail = removed
	var change := _commit_health(ctx,result.amount,ctx.actor().id,event.kind)
	result.overkill = result.amount - change.amount
	result.amount = change.amount
	result.lethal = change.lethal()
	event.capture_hit(result)
	ctx.last_health_event = event
	if result.landed: event.attack_modifier = modifier_id
	var action := ctx.direct_action()
	if action: action.result.hit(ctx.target().id,result)
	ctx.damage += result.amount
	ctx.flush_hit_removals()
	if result.chance_block:
		ctx.target().notify(CombatReaction.Hook.BLOCK,ctx,result)
	_damage_events(ctx,change)
	ctx.dispatcher.dispatch(CombatReaction.Hook.HIT_RESOLVED,ctx,result,ctx.actor(),ctx.target())
	_finish_loss(ctx,change)
	return result

## Damage without a hit roll, mitigation, on-hit effects or weapon adrenaline.
static func indirect_damage(ctx: EffectContext, amount: int) -> int:
	if not ctx.target_alive(): return 0
	var event := ctx.record(BattleEvent.INDIRECT_DAMAGE)
	if ctx.trigger_status:
		event.status_icon = ctx.trigger_status.definition.icon
		event.status_tint = ctx.trigger_status.definition.tint
	var change := _commit_health(ctx,amount,ctx.actor().id,event.kind)
	event.amount = change.amount
	event.lethal = change.lethal()
	_damage_events(ctx,change)
	_finish_loss(ctx,change)
	return change.amount

static func periodic_hit(ctx: EffectContext, status: StatusInstance, amount := -1, weights: Dictionary[int, int] = {}) -> void:
	var event := ctx.record_periodic(status,BattleEvent.PERIODIC_DAMAGE)
	event.periodic_weights = weights
	# The last tick can remove the status before the view consumes this event.
	event.status_icon = status.definition.icon
	event.status_tint = status.definition.tint
	event.origin = BattleEvent.Origin.STATUS
	event.emitter_id = status.definition.id
	event.application_version = status.version
	event.application_owner_id = ctx.target().id
	event.source_skill_id = status.skill_id
	event.activation_id = status.activation_id
	event.binding_id = status.binding_id
	event.status_id = status.definition.id
	event.status_title = status.definition.title
	var incoming := status.potency if amount < 0 else amount
	var change := _commit_health(ctx,incoming,status.source_id,event.kind)
	change.status = status
	event.amount = change.amount
	event.lethal = change.lethal()
	_damage_events(ctx,change)
	if status.definition.category == StatusDefinition.Category.AILMENT:
		ctx.dispatcher.dispatch(CombatReaction.Hook.AILMENT_TICK,ctx,change,ctx.target(),ctx.actor() if status.source_id >= 0 else null)
	_finish_loss(ctx,change)

## Commit once, after every effect that may change capacity. Callbacks receive
## the original transition even if a nested reaction changes health again.
static func _commit_health(ctx: EffectContext, requested: int, source: int, kind: StringName) -> HealthChange:
	var target := ctx.target()
	var change := HealthChange.new()
	change.before = target.health
	change.maximum = target.max_health
	change.kind = kind
	change.source_id = source
	if kind == BattleEvent.HEAL:
		change.amount = clampi(requested,0,change.maximum - change.before)
		target.health += change.amount
	else:
		change.amount = 0 if target.invincible else clampi(requested,0,change.before)
		target.health -= change.amount
	change.after = target.health
	return change

static func _finish_loss(ctx: EffectContext, change: HealthChange) -> void:
	if not change.lethal(): return
	ctx.target().clear_temporary()
	if change.status:
		ctx.record_periodic(change.status,BattleEvent.DEFEAT)
	else:
		ctx.record(BattleEvent.DEFEAT)

static func _damage_events(ctx: EffectContext, change: HealthChange) -> void:
	if not change.amount: return
	ctx.target().notify(CombatReaction.Hook.DAMAGE_TAKEN,ctx,change)
	if change.lethal():
		if change.source_id >= 0: ctx.actor().notify(CombatReaction.Hook.KILL,ctx,change)
	elif ctx.target_alive():
		ctx.target().notify(CombatReaction.Hook.HEALTH_CROSSING,ctx,change)
