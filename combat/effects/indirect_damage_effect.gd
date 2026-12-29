class_name IndirectDamageEffect
extends SkillEffect

@export var amount_formula: EffectFormula

func formula() -> EffectFormula:
	return amount_formula

@export var amount := 1
@export var amount_scaling: AttributeScaling

func resolve(context: EffectContext) -> void:
	context.indirect_damage(roundi(scaled(amount,context)))

func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func display_amount() -> int:
	return amount

func scale_enemy(multiplier: float) -> void:
	amount = roundi(amount * multiplier)

func describe() -> String:
	return "%d damage ignoring armor and Guard" % amount + formula_text()

func scalable_values() -> Array[Value]:
	return [Value.new(amount,amount_scaling,func(v: float): amount = roundi(v),Value.Unit.COUNT,Value.Role.DAMAGE)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount < 0: errors.append("Invalid indirect damage")
	return errors
