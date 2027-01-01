@tool
@abstract
class_name SkillEffect
extends Resource

@export var key: StringName

func formula() -> EffectFormula:
	return null

func scaled(base: float, ctx: EffectContext) -> float:
	return formula().evaluate(base,ctx) if formula() else base

func formula_text() -> String:
	return formula().describe() if formula() else ""

func dependencies() -> Array[StatusDefinition]:
	var refs: Array[StatusDefinition] = []
	refs.assign(referenced_statuses())
	for binding in scalable_values():
		refs.append_array(binding.parameter.dependencies())
	return refs

func formulas() -> Array[EffectFormula]:
	var result: Array[EffectFormula] = []
	for binding in scalable_values():
		if binding.parameter.formula: result.append(binding.parameter.formula)
	return result

enum Parameter { AMOUNT, BONUS, REDUCTION, STACKS, DAMAGE_PER_SECOND, SECONDS, WEAPON_PERCENT, BONUS_PERCENT }

@abstract func resolve(context: EffectContext) -> void


func produces_hit() -> bool:
	return false

func resolve_hit(_context: EffectContext) -> HitResult:
	return null

func display_amount() -> int:
	return 0

func gameplay_tags() -> Array[StringName]:
	return []

func can_target(_target: CombatantState) -> bool:
	return true


enum Relation { PRODUCES, EXPLOITS, CONSUMES }
const RELATIONS := [&"produces",&"exploits",&"consumes"]

class Relationship:
	var kind: Relation
	var status: StatusDefinition
	func _init(type: Relation, definition: StatusDefinition) -> void:
		kind = type
		status = definition

func links() -> Array[Relationship]:
	return []


const Value = preload("res://combat/definitions/scalable_value.gd")

func scalable_values() -> Array[Value]:
	return []

func tune(ranks: Dictionary, seen := {}) -> void:
	for value in scalable_values():
		value.tune(ranks,seen)

func scale_enemy(_multiplier: float) -> void:
	pass

func scaling_description() -> PackedStringArray:
	return Value.descriptions(scalable_values())

func validate() -> PackedStringArray:
	return Value.errors(scalable_values())

func describe() -> String:
	return ""

func describe_for(_attack: float) -> String:
	return describe()

func preview_text(attack: float, _modifiers: ActionExecutionModifiers) -> String:
	return describe_for(attack)

func glossary() -> String:
	return ""


func children() -> Array[SkillEffect]:
	return []

func parameters() -> Dictionary:
	return {}

func referenced_statuses() -> Array[StatusDefinition]:
	return []


func rejection_for(_actor: CombatantState, target: CombatantState) -> String:
	return target_rejection(target)

func target_rejection(target: CombatantState) -> String:
	return "" if can_target(target) else "Invalid target"

func scaling_rules() -> Array[AttributeScaling]:
	return Value.rules(scalable_values())
