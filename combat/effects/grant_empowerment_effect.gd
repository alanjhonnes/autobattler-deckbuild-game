@tool
class_name GrantEmpowermentEffect
extends ApplyStatusEffect

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status is EmpowermentDefinition or stack_count != 1 or stack_count_parameter.formula:
		errors.append("Expected exactly one empowerment")
	return errors

func describe() -> String:
	return status.description + formula_text()
