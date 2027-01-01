@tool
class_name ScalableParameter
extends Resource

@export var base := 0.0
@export var scaling: AttributeScaling
@export var formula: EffectFormula

func _init(initial := 0.0) -> void:
	base = initial

func evaluate(ctx: EffectContext, starting_value := base) -> float:
	return formula.evaluate(starting_value,ctx) if formula else starting_value

func for_caster(actor: CombatantState) -> float:
	return formula.calculate(base,actor,actor) if formula else base

## Final conversion only. Counteract float error at whole-number boundaries.
static func to_integer(result: float, dynamic: bool) -> int:
	return floori(result + 1e-9) if dynamic else roundi(result)

func integer(result: float) -> int:
	return to_integer(result,formula != null)

func evaluate_int(ctx: EffectContext) -> int:
	return integer(evaluate(ctx))

func rule_text() -> String:
	return formula.describe() if formula else ""

func dependencies() -> Array[StatusDefinition]:
	var result: Array[StatusDefinition] = []
	if formula:
		for term in formula.terms:
			if not term or not term.value: continue
			var dependency := preload("status_usage.gd").value_status(term.value)
			if dependency: result.append(dependency)
	return result
