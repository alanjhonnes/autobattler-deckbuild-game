class_name PeriodicDamageBehavior
extends StatusBehavior

func listens_to(_hook: CombatReaction.Hook) -> bool:
	return false

@export var interval := 1.0

func due(elapsed: int) -> bool:
	return elapsed % maxi(1,BattleState.ticks(interval)) == 0

func tick(context: EffectContext, status: StatusInstance) -> void:
	var ticks := maxi(1, BattleState.ticks(interval))
	if status.elapsed % ticks == 0:
		context.periodic_hit(status,_through(status,status.elapsed) - _through(status,status.elapsed-ticks))

func _through(status: StatusInstance, elapsed: int) -> int:
	return roundi(elapsed * (float(status.potency) / BattleState.HZ))

func pending_damage(status: StatusInstance) -> int:
	var step := maxi(1,BattleState.ticks(interval))
	var end := status.elapsed + status.remaining
	return _through(status,end - end % step) - _through(status,status.elapsed - status.elapsed % step)


func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func validate() -> PackedStringArray:
	return PackedStringArray(["periodic interval must be positive"]) if not is_finite(interval) or interval <= 0 else PackedStringArray()
