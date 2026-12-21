class_name HealEffect
extends SkillEffect

@export_range(1, 1000) var amount := 30


func resolve(context: EffectContext) -> void:
	context.heal(amount)
