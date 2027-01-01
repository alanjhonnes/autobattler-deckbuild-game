@tool
class_name EffectFormula
extends Resource

@export var terms: Array[FormulaTerm] = []
@export var minimum := 0.0
@export var maximum := -1.0

func evaluate(base: float, ctx: EffectContext) -> float:
	return calculate(base,ctx.actor(),ctx.target(),ctx)

func calculate(base: float, actor: CombatantState, target: CombatantState, ctx: EffectContext = null) -> float:
	var flat := base
	var increase := 0.0
	var more := 1.0
	for term in terms:
		var contribution := term.coefficient * term.value.read(actor,target,ctx)
		match term.operation:
			FormulaTerm.Operation.ADD: flat += contribution
			FormulaTerm.Operation.INCREASE: increase += contribution
			FormulaTerm.Operation.MORE: more *= maxf(0.0,1.0 + contribution)
	var result := maxf(minimum, flat * maxf(0.0,1.0 + increase) * more)
	return minf(maximum,result) if maximum >= 0 else result

func valid(event_allowed: bool, caster_only := false) -> bool:
	if not terms or not is_finite(minimum) or not is_finite(maximum) or minimum < 0 or (maximum != -1 and maximum < minimum): return false
	for term in terms:
		if not term or not term.valid(event_allowed,caster_only): return false
	return true

func describe() -> String:
	var text := ""
	for op in FormulaTerm.Operation.values():
		for term in terms:
			if term.operation == op:
				if op == FormulaTerm.Operation.ADD:
					text += (" − " if term.coefficient < 0 else " + ") + term.describe().trim_prefix("-")
				else:
					text += ", " + term.describe()
	if minimum: text += " (min %s)" % minimum
	if maximum >= 0: text += " (max %s)" % maximum
	return text
