class_name CleanseEffect
extends SkillEffect

@export var category := StatusDefinition.Category.AILMENT
@export_range(1, 20) var stacks := 2
@export var stacks_scaling: AttributeScaling


func can_target(target: CombatantState) -> bool:
	return not target.in_category(category).is_empty()


func resolve(context: EffectContext) -> void:
	context.cleanse(stacks, category)


func scalable_values() -> Array[Value]:
	return [Value.new(stacks, stacks_scaling, func(v: float): stacks = roundi(v),Value.Unit.COUNT,Value.Role.STACKS)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if stacks <= 0: errors.append("invalid cleanse parameter")
	return errors


func describe() -> String:
	return "Remove up to %d newest %s stacks" % [stacks,category_name(category)]


func glossary() -> String:
	return "Each %s stack has its own potency and duration." % category_name(category)


func parameters() -> Dictionary:
	return {Parameter.STACKS: stacks}


func target_rejection(target: CombatantState) -> String:
	return "" if can_target(target) else "No %ss to cleanse" % category_name(category)

static func category_name(type: StatusDefinition.Category) -> String:
	return String(StatusDefinition.Category.keys()[type]).to_lower()
