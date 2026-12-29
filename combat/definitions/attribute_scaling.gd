class_name AttributeScaling
extends Resource

@export var weights: Dictionary[StringName, float] = {}
@export var gain := 0.1
@export var minimum := 0.0
@export var integer := true

func apply(base: float, ranks: Dictionary) -> float:
	var result := base * multiplier(ranks)
	return roundf(result) if integer else result

func weighted_rank(ranks: Dictionary) -> float:
	var rank := 0.0
	for key in weights:
		rank += weights[key] * float(ranks.get(key, 0))
	return rank

func multiplier(ranks: Dictionary) -> float:
	return maxf(minimum, 1.0 + gain * weighted_rank(ranks))

func describe(value: float) -> String:
	return "%s  %s" % [" + ".join(weights.keys()), str(value)]

func valid() -> bool:
	if not is_finite(gain) or not is_finite(minimum) or minimum < 0:
		return false
	for weight in weights.values():
		if not is_finite(weight):
			return false
	return true
