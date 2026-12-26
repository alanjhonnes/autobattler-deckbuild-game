class_name ProtectionEffect
extends SkillEffect

@export var status: StatusDefinition = preload("res://content/statuses/aegis.tres")

@export_range(1, 100) var reduction := 6
@export_range(0.1, 60.0) var duration := 6.0
@export var reduction_scaling: AttributeScaling


func resolve(context: EffectContext) -> void:
	context.apply_status(status, reduction, duration)


func relationships() -> Dictionary:
	return {&"produces": status.id}


func scalable_values() -> Array[Value]:
	return [Value.new(reduction, reduction_scaling, func(v: float): reduction = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0 or not is_finite(duration) or duration <= 0: errors.append("invalid protection parameter")
	return errors


func describe() -> String:
	return "−%d per hit for %.1fs" % [reduction, duration]


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction}


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
