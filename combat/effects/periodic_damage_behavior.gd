class_name PeriodicDamageBehavior
extends StatusBehavior

@export var interval := 1.0

func tick(context: EffectContext, status: StatusInstance) -> void:
	var ticks := maxi(1, BattleState.ticks(interval))
	if status.elapsed % ticks == 0:
		var rate := float(status.potency) / BattleState.HZ
		context.periodic_hit(status,roundi(status.elapsed * rate) - roundi((status.elapsed-ticks)*rate))


func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func validate() -> PackedStringArray:
	return PackedStringArray(["periodic interval must be positive"]) if not is_finite(interval) or interval <= 0 else PackedStringArray()
