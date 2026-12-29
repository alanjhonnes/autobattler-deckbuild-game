class_name HealEffect
extends SkillEffect

var amount_formula: EffectFormula:
	get: return amount_parameter.formula
	set(value): amount_parameter.formula = value

func formula() -> EffectFormula:
	return amount_formula

@export var amount_parameter := ScalableParameter.new(30)
var amount: int:
	get: return roundi(amount_parameter.base)
	set(value): amount_parameter.base = value


enum HealBasis { FLAT, HIT_DAMAGE_PERCENT, ENERGY_PERCENT_FROM_STATUS }
@export var basis := HealBasis.FLAT

func display_amount() -> int:
	return amount

func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.HEALING]

func resolve(context: EffectContext) -> void:
	match basis:
		HealBasis.HIT_DAMAGE_PERCENT:
			var hit := context.trigger_result as HitResult
			if hit: context.heal(hit.amount * amount / 100.0)
		HealBasis.ENERGY_PERCENT_FROM_STATUS:
			if context.action and context.trigger_status:
				context.heal(context.action.energy_paid * context.trigger_status.potency / 100.0)
		_: context.heal(amount_parameter.evaluate(context),null,amount_formula != null)


func scalable_values() -> Array[Value]:
	return [Value.new(amount_parameter, Value.Unit.COUNT, Value.Role.HEALING)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount_formula and basis != HealBasis.FLAT: errors.append("Formula requires flat heal basis")
	if amount < 0: errors.append("invalid heal parameter")
	return errors


func describe() -> String:
	if basis == HealBasis.HIT_DAMAGE_PERCENT: return "Heal self for %d%% of damage dealt" % amount
	return "Restore %d HP" % amount + formula_text()


func preview_text(_attack: float, modifiers: ActionExecutionModifiers) -> String:
	if amount_formula or basis != HealBasis.FLAT: return describe()
	return "Restore %d HP" % modifiers.magnitude(EmpowermentModifier.Stat.HEALING,amount)

func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount}
