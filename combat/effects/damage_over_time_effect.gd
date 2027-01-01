@tool
class_name DamageOverTimeEffect
extends ApplyStatusEffect

# Ailments share a rate across skills. Other periodic effects (e.g. hexes)
# can supply their own scalable potency.
func strength() -> int:
	return status.damage_per_second if status and status.damage_per_second else potency

func application_amount(context: EffectContext) -> float:
	if status.damage_per_second: return status.damage_per_second
	return super.application_amount(context)

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.COUNT, Value.Role.RATE)

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or not status.behaviors.any(func(b): return b is PeriodicDamageBehavior):
		errors.append("Expected a periodic damage status")
	elif status.damage_per_second and (potency or potency_parameter.scaling or amount_formula):
		errors.append("Scale stacks instead of overriding status damage")
	return errors

func scale_enemy(multiplier: float) -> void:
	if status.damage_per_second:
		stack_count = clampi(roundi(stack_count * multiplier),1,MAX_APPLICATIONS)
	else:
		potency = roundi(potency * multiplier)

func describe() -> String:
	if status.category == StatusDefinition.Category.AILMENT: return super.describe()
	return "%s %d/s for %ss" % [status.title,strength(),parameters()[Parameter.SECONDS]] + formula_text()

func glossary() -> String:
	return "%s deals %d damage per second for %s seconds per stack." % [status.title,strength(),parameters()[Parameter.SECONDS]]

func parameters() -> Dictionary:
	var values := super.parameters()
	values[Parameter.DAMAGE_PER_SECOND] = strength()
	return values
