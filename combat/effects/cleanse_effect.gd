class_name CleanseEffect
extends SkillEffect

@export_range(1, 20) var stacks := 2


func can_target(target: CombatantState) -> bool:
	return not target.ailments.is_empty()


func resolve(context: EffectContext) -> void:
	context.cleanse(stacks)
