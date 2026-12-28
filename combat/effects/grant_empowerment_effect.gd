class_name GrantEmpowermentEffect
extends ApplyStatusEffect

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status is EmpowermentDefinition or stack_count != 1:
		errors.append("Expected exactly one empowerment")
	return errors

func describe() -> String:
	return status.description
