class_name RestoreEnergyEffect
extends SkillEffect

@export var per_adrenaline := 1

func display_amount() -> int:
	return per_adrenaline

func resolve(context: EffectContext) -> void:
	if context.action: context.gain_energy(per_adrenaline * context.action.adrenaline_paid)
