@tool
class_name RestoreEnergyEffect
extends SkillEffect

@export var flat_parameter := ScalableParameter.new(0)
var flat: int:
	get: return roundi(flat_parameter.base)
	set(value): flat_parameter.base = value
@export var per_adrenaline := 1

func display_amount() -> int:
	return flat if flat or flat_parameter.formula else per_adrenaline

func scalable_values() -> Array[Value]:
	return [Value.new(flat_parameter,Value.Unit.COUNT,Value.Role.REFUND)]

func resolve(context: EffectContext) -> void:
	if flat or flat_parameter.formula: context.gain_energy(flat_parameter.evaluate_int(context))
	elif context.action: context.gain_energy(per_adrenaline * context.action.adrenaline_paid)

func describe() -> String:
	return "Recover %s%s energy" % [str(flat_parameter.base).trim_suffix(".0"),flat_parameter.rule_text()] if flat or flat_parameter.formula else ""
