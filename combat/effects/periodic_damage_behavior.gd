class_name PeriodicDamageBehavior
extends StatusBehavior

func listens_to(_hook: CombatReaction.Hook) -> bool:
	return false

@export var interval := 1.0

func due(elapsed: int) -> bool:
	return elapsed % interval_ticks() == 0

func interval_ticks() -> int:
	return maxi(1,BattleState.ticks(interval))

func tick_damage(status: StatusInstance) -> int:
	return _through(status,status.elapsed) - _through(status,status.elapsed - interval_ticks())

func tick_group(context: EffectContext, stacks: Array) -> void:
	var total := 0
	var weights: Dictionary[int, int] = {}
	var leader: StatusInstance
	for stack: StatusInstance in stacks:
		if not context.target().status_index.contains(stack) or not due(stack.elapsed): continue
		if not leader: leader = stack
		var amount := tick_damage(stack)
		total += amount
		weights[stack.source_id] = weights.get(stack.source_id,0) + amount
	if leader: context.periodic_hit(leader,total,weights)

func tick(context: EffectContext, status: StatusInstance) -> void:
	if due(status.elapsed): context.periodic_hit(status,tick_damage(status))

func _through(status: StatusInstance, elapsed: int) -> int:
	return roundi(elapsed * (float(status.potency) / BattleState.HZ))

func pending_damage(status: StatusInstance) -> int:
	var step := interval_ticks()
	var end := status.elapsed + status.remaining
	return _through(status,end - end % step) - _through(status,status.elapsed - status.elapsed % step)


func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func validate() -> PackedStringArray:
	return PackedStringArray(["periodic interval must be positive"]) if not is_finite(interval) or interval <= 0 else PackedStringArray()
