class_name RestoreEnergyEffect
extends SkillEffect

@export var to_caster := false
@export var flat_parameter := ScalableParameter.new(0)
var flat: int:
	get: return roundi(flat_parameter.base)
	set(value): flat_parameter.base = value
@export var per_adrenaline := 1

func display_amount() -> int:
	return flat if flat else per_adrenaline

func scalable_values() -> Array[Value]:
	return [Value.new(flat_parameter,Value.Unit.COUNT,Value.Role.REFUND)]

func resolve(context: EffectContext) -> void:
	var recipient := context.linked(context.trigger_result,true) if to_caster else context
	if flat: recipient.gain_energy(flat)
	elif context.action: recipient.gain_energy(per_adrenaline * context.action.adrenaline_paid)

func describe() -> String:
	return "Recover %d energy" % flat if to_caster and flat else ""
