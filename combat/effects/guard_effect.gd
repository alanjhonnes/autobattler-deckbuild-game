class_name GuardEffect
extends ApplyStatusEffect

func _init() -> void:
	status = preload("res://content/statuses/guard.tres")

@export var reduction := 12
@export var reduction_scaling: AttributeScaling


func set_strength(value: int) -> void:
	reduction = value

func strength() -> int:
	return reduction

func scalable_values() -> Array[Value]:
	return [Value.new(reduction, reduction_scaling, func(v: float): reduction = roundi(v),Value.Unit.COUNT,Value.Role.REDUCTION)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0: errors.append("invalid guard parameter")
	return errors


func describe() -> String:
	return "Self −%d next hit" % reduction + formula_text()


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction}
