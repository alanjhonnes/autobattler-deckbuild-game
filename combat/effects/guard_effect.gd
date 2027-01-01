@tool
class_name GuardEffect
extends ApplyStatusEffect

func _init() -> void:
	status = preload("res://content/statuses/guard.tres")
	potency = 12

var reduction: int:
	get: return potency
	set(value): potency = value


func set_strength(value: int) -> void:
	reduction = value

func strength() -> int:
	return reduction

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.COUNT, Value.Role.REDUCTION)

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0: errors.append("invalid guard parameter")
	return errors


func describe() -> String:
	return "Self −%d next hit" % reduction + formula_text()


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction}
