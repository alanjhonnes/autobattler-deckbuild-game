@tool
extends HealEffect

@export var stacks := 3
@export var per_stack := 12

func resolve(context: EffectContext) -> void:
	var removed := context.cleanse(stacks).removed.size()
	context.heal(amount_parameter.evaluate(context) + per_stack * removed)

func describe() -> String:
	return "Remove up to %d newest ailment stacks. Restore %d HP plus %d HP per stack removed." % [stacks, amount, per_stack]

func preview_text(_attack: float, _modifiers: ActionExecutionModifiers) -> String:
	return describe()

func validate() -> PackedStringArray:
	var errors := super.validate()
	if stacks <= 0 or per_stack < 0: errors.append("Invalid cleanse or healing amount")
	return errors
