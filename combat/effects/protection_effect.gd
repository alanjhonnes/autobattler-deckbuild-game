@tool
class_name ProtectionEffect
extends ApplyStatusEffect

func _init() -> void:
	status = preload("res://content/statuses/aegis.tres")
	potency = 6
	duration_override = 6

var reduction: int:
	get: return roundi(potency_parameter.base)
	set(value): potency_parameter.base = value
var duration: float:
	get: return duration_parameter.base
	set(value): duration_parameter.base = value


func set_strength(value: int) -> void:
	reduction = value

func strength() -> int:
	return reduction

func lifetime() -> float:
	return duration

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.COUNT, Value.Role.REDUCTION)

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0 or not is_finite(duration) or duration <= 0: errors.append("invalid protection parameter")
	return errors


func describe() -> String:
	return "−%d per hit for %.1fs" % [reduction, duration] + formula_text()


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction, Parameter.SECONDS: duration}
