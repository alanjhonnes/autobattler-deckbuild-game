@tool
extends StatusBehavior

func listens_to(_hook: CombatReaction.Hook) -> bool:
	return false

func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.HEALING]

func tick(context: EffectContext, status: StatusInstance) -> void:
	if status.elapsed % BattleState.HZ != 0:
		return
	# Round cumulative healing, so fractional points never vanish between ticks.
	var second := status.elapsed / BattleState.HZ
	var rate := status.potency / status.definition.duration
	context.heal(roundi(second * rate) - roundi((second - 1) * rate), status)
