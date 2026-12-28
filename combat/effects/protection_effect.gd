class_name ProtectionEffect
extends ApplyStatusEffect

func _init() -> void:
	status = preload("res://content/statuses/aegis.tres")

@export_range(1, 100) var reduction := 6
@export_range(0.1, 60.0) var duration := 6.0
@export var reduction_scaling: AttributeScaling


func set_strength(value: int) -> void:
	reduction = value

func strength() -> int:
	return reduction

func lifetime() -> float:
	return duration

func scalable_values() -> Array[Value]:
	return [Value.new(reduction, reduction_scaling, func(v: float): reduction = roundi(v),Value.Unit.COUNT,Value.Role.REDUCTION)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0 or not is_finite(duration) or duration <= 0: errors.append("invalid protection parameter")
	return errors


func describe() -> String:
	return "−%d per hit for %.1fs" % [reduction, duration]


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction, Parameter.SECONDS: duration}
