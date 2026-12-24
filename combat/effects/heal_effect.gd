class_name HealEffect
extends SkillEffect

@export_range(1, 1000) var amount := 30
@export var amount_scaling: AttributeScaling


func resolve(context: EffectContext) -> void:
	context.heal(amount)


func tune(ranks: Dictionary) -> void:
	if amount_scaling: amount = amount_scaling.apply(amount, ranks)


func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	if amount_scaling: parts.append(amount_scaling.describe(amount))
	return parts


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if amount < 0: errors.append("invalid heal parameter")
	if amount_scaling and not amount_scaling.valid(): errors.append("invalid amount scaling")
	return errors


func describe() -> String:
	return "Restore %d HP" % amount


func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount}


func scaling_rules() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if amount_scaling: result.append(amount_scaling)
	return result
