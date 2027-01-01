@tool
class_name AttributeScaling
extends Resource

@export var weights: Dictionary[StringName, float] = {}
@export var gain := 0.1
## Add a fixed amount per completed interval instead of multiplying the base.
@export var add_per_step := 0.0
@export_range(1,100) var step_ranks := 1
@export var minimum := 0.0
@export var integer := true

func apply(base: float, ranks: Dictionary, precise := false, fixed_coefficient := false) -> float:
	var result: float
	if add_per_step != 0:
		result = maxf(minimum,base + add_per_step * floorf(weighted_rank(ranks) / maxi(1,step_ranks)))
	elif fixed_coefficient:
		result = base + gain * weighted_rank(ranks)
	else:
		result = base * multiplier(ranks)
	return roundf(result) if integer and not precise else result

func weighted_rank(ranks: Dictionary) -> float:
	var rank := 0.0
	for key in weights:
		rank += weights[key] * float(ranks.get(key, 0))
	return rank

func multiplier(ranks: Dictionary) -> float:
	return maxf(minimum, 1.0 + gain * weighted_rank(ranks))

func growth(label: String, suffix := "", fixed_coefficient := false) -> PackedStringArray:
	var lines := PackedStringArray()
	if add_per_step != 0:
		var sources := PackedStringArray()
		for attribute in weights:
			var weight := weights[attribute]
			sources.append(str(attribute) if weight == 1 else "%s x %s" % [weight,attribute])
		var cadence := "per rank" if step_ranks == 1 else "every %d ranks" % step_ranks
		lines.append("%s   %s%s%s %s %s" % [" + ".join(sources),"+" if add_per_step > 0 else "",str(add_per_step).trim_suffix(".0"),suffix,label,cadence])
	else:
		for attribute in weights:
			var delta := gain * weights[attribute]
			var change := "%+.3f" % delta if fixed_coefficient else "%+.2f%%" % (delta * 100)
			lines.append("%s   %s %s per rank" % [attribute,change,label])
	return lines

func describe(value: float) -> String:
	return "%s  %s" % [" + ".join(weights.keys()), str(value)]

func valid() -> bool:
	if step_ranks < 1 or not is_finite(add_per_step): return false
	if not is_finite(gain) or not is_finite(minimum) or minimum < 0:
		return false
	for weight in weights.values():
		if not is_finite(weight):
			return false
	return true
