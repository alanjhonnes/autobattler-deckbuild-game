@tool
extends Resource

enum Operation { FLAT, INCREASED, MULTIPLY, OVERRIDE }

@export var stat := CombatStat.Type.ATTACK
@export var operation := Operation.FLAT
@export var value_parameter: ScalableParameter
@export var value := 0.0:
	get: return value_parameter.base if value_parameter else value
## Higher priority wins. Equal priorities use the last applied source.
@export var priority := 0

static func validate_all(entries: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	for entry in entries:
		if not entry or not is_finite(entry.value):
			errors.append("Invalid stat modifier")
		elif entry.stat < 0 or entry.stat >= CombatStat.Type.size() or entry.operation < 0 or entry.operation >= Operation.size():
			errors.append("Unknown stat or operation")
		elif entry.operation == Operation.MULTIPLY and entry.value < 0:
			errors.append("Negative stat multiplier")
	return errors
