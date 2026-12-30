class_name RestoreEnergyEffect
extends SkillEffect

@export var flat := 0
@export var per_adrenaline := 1

func display_amount() -> int:
	return flat if flat else per_adrenaline

func resolve(context: EffectContext) -> void:
	if flat: context.gain_energy(flat)
	elif context.action: context.gain_energy(per_adrenaline * context.action.adrenaline_paid)
