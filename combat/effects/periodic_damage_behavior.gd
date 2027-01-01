@tool
class_name PeriodicDamageBehavior
extends StatusBehavior

func listens_to(_hook: CombatReaction.Hook) -> bool:
	return false

@export var interval := 1.0

func due(status: StatusInstance) -> bool:
	var step := interval_ticks()
	if not status.timed or status.definition.category != StatusDefinition.Category.AILMENT:
		return status.elapsed % step == 0
	if status.remaining == 0: return status.elapsed > status.paid_through
	# A late joiner may reach the common tick before it has a full interval left.
	return status.elapsed % step == 0 and status.elapsed + status.remaining - status.paid_through >= step

func interval_ticks() -> int:
	return maxi(1,BattleState.ticks(interval))

func tick_damage(status: StatusInstance) -> int:
	return _through(status,status.elapsed) - _through(status,status.elapsed - interval_ticks())

# Keep fractional contributions in simulation ticks until the group is summed.
func _collect(status: StatusInstance) -> int:
	var step := interval_ticks()
	var previous := status.paid_through - status.paid_through % step
	var span := status.elapsed - status.paid_through if status.timed and status.remaining == 0 else step
	status.paid_through += span
	# Preserve cumulative rounding for custom rates such as 3 HP every two half-second ticks.
	if step % BattleState.HZ != 0:
		return (_through(status,previous + span) - _through(status,previous)) * BattleState.HZ
	return status.potency * span

func _scaled(context: EffectContext, stack: StatusInstance, amount: int) -> int:
	var source := context.battle.unit(stack.source_id) if context.battle else null
	if not source: return amount
	return roundi(amount * source.stats.get_value(CombatStat.Type.PERIODIC_DAMAGE_DEALT))

func tick_group(context: EffectContext, stacks: Array) -> void:
	var total := 0
	var weights: Dictionary[int, int] = {}
	var leader: StatusInstance
	for stack: StatusInstance in stacks:
		if not context.target().status_index.contains(stack) or not due(stack): continue
		if not leader: leader = stack
		var amount := _scaled(context,stack,_collect(stack))
		total += amount
		weights[stack.source_id] = weights.get(stack.source_id,0) + amount
	var damage := roundi(float(total) / BattleState.HZ)
	if leader and damage > 0: context.periodic_hit(leader,damage,weights)

func tick(context: EffectContext, status: StatusInstance) -> void:
	if not due(status): return
	if status.definition.category == StatusDefinition.Category.AILMENT:
		var damage := roundi(float(_scaled(context,status,_collect(status))) / BattleState.HZ)
		if damage > 0: context.periodic_hit(status,damage)
	else:
		context.periodic_hit(status,_scaled(context,status,tick_damage(status)))

func _through(status: StatusInstance, elapsed: int) -> int:
	return roundi(elapsed * (float(status.potency) / BattleState.HZ))

func pending_damage(status: StatusInstance) -> int:
	var step := interval_ticks()
	var end := status.elapsed + status.remaining
	if status.definition.category == StatusDefinition.Category.AILMENT:
		var previous := status.paid_through - status.paid_through % step
		return _through(status,previous + maxi(0,end - status.paid_through)) - _through(status,previous)
	return _through(status,end - end % step) - _through(status,status.elapsed - status.elapsed % step)


func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func validate() -> PackedStringArray:
	return PackedStringArray(["periodic interval must be positive"]) if not is_finite(interval) or interval <= 0 else PackedStringArray()
