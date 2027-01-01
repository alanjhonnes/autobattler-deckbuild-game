@tool
class_name CleanseEffect
extends SkillEffect

@export var optional := false
@export var required_types: Array[StringName] = []
@export var category := StatusDefinition.Category.AILMENT
@export var stacks_parameter := ScalableParameter.new(2)
var stacks: int:
	get: return roundi(stacks_parameter.base)
	set(value): stacks_parameter.base = value


func can_target(target: CombatantState) -> bool:
	for stack in target.in_category(category):
		if GameplayTag.matches(stack.carried_types,required_types,[]): return true
	return false


func resolve(context: EffectContext) -> void:
	context.cleanse(stacks, category, required_types)


func scalable_values() -> Array[Value]:
	return [Value.new(stacks_parameter, Value.Unit.COUNT, Value.Role.STACKS)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if stacks_parameter.formula: errors.append("Cleanse does not support formulas")
	if stacks <= 0: errors.append("invalid cleanse parameter")
	return errors


func describe() -> String:
	var label := category_name(category)
	if required_types: label += " (" + ", ".join(required_types) + ")"
	return "Remove up to %d newest %s stacks" % [stacks,label]


func glossary() -> String:
	return "Each %s stack has its own potency and duration." % category_name(category)


func parameters() -> Dictionary:
	return {Parameter.STACKS: stacks}


func target_rejection(target: CombatantState) -> String:
	return "" if optional or can_target(target) else "No %ss to cleanse" % category_name(category)

static func category_name(type: StatusDefinition.Category) -> String:
	return String(StatusDefinition.Category.keys()[type]).to_lower()
