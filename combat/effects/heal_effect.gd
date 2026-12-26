class_name HealEffect
extends SkillEffect

@export_range(1, 1000) var amount := 30
@export var amount_scaling: AttributeScaling


func resolve(context: EffectContext) -> void:
	context.heal(amount)


func scalable_values() -> Array[Value]:
	return [Value.new(amount, amount_scaling, func(v: float): amount = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount < 0: errors.append("invalid heal parameter")
	return errors


func describe() -> String:
	return "Restore %d HP" % amount


func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount}
