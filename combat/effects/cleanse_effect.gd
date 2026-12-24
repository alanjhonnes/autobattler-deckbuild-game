class_name CleanseEffect
extends SkillEffect

@export var category := StatusDefinition.Category.AILMENT
@export_range(1, 20) var stacks := 2
@export var stacks_scaling: AttributeScaling


func can_target(target: CombatantState) -> bool:
	return not target.in_category(category).is_empty()


func resolve(context: EffectContext) -> void:
	context.cleanse(stacks, category)


func tune(ranks: Dictionary) -> void:
	if stacks_scaling: stacks = stacks_scaling.apply(stacks, ranks)


func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	if stacks_scaling: parts.append(stacks_scaling.describe(stacks))
	return parts


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if stacks <= 0: errors.append("invalid cleanse parameter")
	if stacks_scaling and not stacks_scaling.valid(): errors.append("invalid stacks scaling")
	return errors


func describe() -> String:
	return "Remove up to %d newest ailment stacks" % stacks


func glossary() -> String:
	return "Each ailment stack has its own potency and duration."


func parameters() -> Dictionary:
	return {Parameter.STACKS: stacks}


func target_rejection(target: CombatantState) -> String:
	return "" if can_target(target) else "No ailments to cleanse"


func scaling_rules() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if stacks_scaling: result.append(stacks_scaling)
	return result
