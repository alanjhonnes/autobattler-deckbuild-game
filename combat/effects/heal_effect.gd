@tool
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
@export var bonus_condition: CombatCondition
@export var bonus_multiplier := 1.0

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
		_:
			var value := amount_parameter.evaluate(context)
			var boosted := bonus_condition != null and bonus_condition.matches(context.actor(),context.target(),context)
			if boosted: value *= bonus_multiplier
			context.heal(value,null,amount_formula != null)
			if boosted and context.last_health_event: context.last_health_event.boosted_heal = true


func scalable_values() -> Array[Value]:
	return [Value.new(amount_parameter, Value.Unit.COUNT, Value.Role.HEALING)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount_formula and basis != HealBasis.FLAT: errors.append("Formula requires flat heal basis")
	if bonus_condition and not bonus_condition.valid(): errors.append("Invalid healing condition")
	if bonus_condition and basis != HealBasis.FLAT: errors.append("Targeted bonuses require flat healing")
	if not is_finite(bonus_multiplier) or bonus_multiplier < 0: errors.append("Invalid heal multiplier")
	if amount < 0: errors.append("invalid heal parameter")
	return errors


func referenced_statuses() -> Array[StatusDefinition]:
	if bonus_condition: return bonus_condition.statuses()
	return []

func _detail() -> String:
	var text := ""
	if bonus_condition: text += " (x%s when %s)" % [bonus_multiplier,bonus_condition.describe()]
	return text

func describe() -> String:
	if basis == HealBasis.HIT_DAMAGE_PERCENT: return "Heal self for %d%% of damage dealt" % amount
	return "Restore %d HP" % amount + formula_text() + _detail()


func preview_text(_attack: float, modifiers: ActionExecutionModifiers) -> String:
	if amount_formula or basis != HealBasis.FLAT: return describe()
	return "Restore %d HP" % modifiers.magnitude(EmpowermentModifier.Stat.HEALING,amount) + _detail()

func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount}
