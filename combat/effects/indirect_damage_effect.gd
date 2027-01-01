@tool
class_name IndirectDamageEffect
extends SkillEffect

var amount_formula: EffectFormula:
	get: return amount_parameter.formula
	set(value): amount_parameter.formula = value

func formula() -> EffectFormula:
	return amount_formula

@export var life_steal := false
@export var amount_parameter := ScalableParameter.new(1)
var amount: int:
	get: return roundi(amount_parameter.base)
	set(value): amount_parameter.base = value

func resolve(context: EffectContext) -> void:
	var dealt := context.indirect_damage(amount_parameter.evaluate_int(context))
	if life_steal and dealt > 0: context.heal_actor(dealt)

func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func display_amount() -> int:
	return amount

func scale_enemy(multiplier: float) -> void:
	amount = roundi(amount * multiplier)

func describe() -> String:
	if life_steal: return "Steal up to %d HP" % amount
	return "%d damage ignoring armor and Guard" % amount + formula_text()

func scalable_values() -> Array[Value]:
	return [Value.new(amount_parameter, Value.Unit.COUNT, Value.Role.DAMAGE)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount < 0: errors.append("Invalid indirect damage")
	return errors
