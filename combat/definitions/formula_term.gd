class_name FormulaTerm
extends Resource

enum Operation { ADD, INCREASE, MORE }
enum ScalingMode { RELATIVE, FIXED }

@export var value: CombatValue
@export var operation := Operation.ADD
## Percentages use fractions, e.g. 0.2 means 20%.
@export var coefficient := 1.0
@export var scaling_mode := ScalingMode.RELATIVE
@export var scaling: AttributeScaling

func tune(ranks: Dictionary) -> void:
	if not scaling: return
	if scaling_mode == ScalingMode.FIXED:
		coefficient += scaling.gain * scaling.weighted_rank(ranks)
	else:
		coefficient *= scaling.multiplier(ranks)

func valid(event_allowed: bool, caster_only: bool) -> bool:
	return value and value.valid(not caster_only,event_allowed) and (not caster_only or value.caster) \
		and is_finite(coefficient) and operation in Operation.values() and scaling_mode in ScalingMode.values() \
		and (not scaling or scaling.valid())

func describe() -> String:
	var label := value.describe()
	var percent := String.num(absf(coefficient) * 100,6).trim_suffix(".0")
	match operation:
		Operation.INCREASE: return "%s%% %s per %s" % [percent,"increased" if coefficient >= 0 else "reduced",label]
		Operation.MORE: return "%s%% %s per %s" % [percent,"more" if coefficient >= 0 else "less",label]
	return "%s × %s" % [coefficient,label]
