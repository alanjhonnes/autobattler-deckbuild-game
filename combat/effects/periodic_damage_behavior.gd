class_name PeriodicDamageBehavior
extends StatusBehavior

@export var interval := 1.0

func tick(context: EffectContext, status: StatusInstance) -> void:
	var ticks := maxi(1, BattleState.ticks(interval))
	if status.elapsed % ticks == 0:
		context.periodic_hit(status)


func validate() -> PackedStringArray:
	return PackedStringArray(["periodic interval must be positive"]) if not is_finite(interval) or interval <= 0 else PackedStringArray()
