class_name EffectFormula
extends Resource

@export var terms: Array[CombatValue] = []
@export var minimum := 0.0
@export var maximum := -1.0

func evaluate(base: float, ctx: EffectContext) -> float:
	var result := base
	for term in terms:
		result += term.coefficient * term.read(ctx.actor(),ctx.target(),ctx)
	result = maxf(minimum,result)
	return minf(maximum,result) if maximum >= 0 else result

func valid(event_allowed: bool) -> bool:
	if not terms or not is_finite(minimum) or not is_finite(maximum) or minimum < 0 or (maximum != -1 and maximum < minimum): return false
	for term in terms:
		if not term or not term.valid(true,event_allowed): return false
	return true

func describe() -> String:
	var parts := PackedStringArray()
	for term in terms: parts.append("%s × %s" % [term.coefficient,term.describe()])
	var suffix := ""
	if minimum: suffix += " (min %s)" % minimum
	if maximum >= 0: suffix += " (max %s)" % maximum
	return " + " + " + ".join(parts) + suffix
