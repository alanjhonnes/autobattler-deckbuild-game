@tool
extends ApplyStatusEffect

@export var percent := false
@export var description: String

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.PERCENT if percent else Value.Unit.COUNT, Value.Role.HEALING)

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not potency_parameter.scaling: errors.append("Missing potency scaling")
	return errors

func describe() -> String:
	return description % [potency, status.duration] + formula_text()
