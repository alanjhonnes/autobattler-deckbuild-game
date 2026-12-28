class_name HealEffect
extends SkillEffect

@export_range(1, 1000) var amount := 30
@export var amount_scaling: AttributeScaling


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
		_: context.heal(amount)


func scalable_values() -> Array[Value]:
	return [Value.new(amount, amount_scaling, func(v: float): amount = roundi(v),Value.Unit.COUNT,Value.Role.HEALING)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if amount < 0: errors.append("invalid heal parameter")
	return errors


func describe() -> String:
	if basis == HealBasis.HIT_DAMAGE_PERCENT: return "Heal self for %d%% of damage dealt" % amount
	return "Restore %d HP" % amount


func preview_text(_attack: float, modifiers: ActionExecutionModifiers) -> String:
	if basis != HealBasis.FLAT: return describe()
	return "Restore %d HP" % modifiers.magnitude(EmpowermentModifier.Stat.HEALING,amount)

func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount}
