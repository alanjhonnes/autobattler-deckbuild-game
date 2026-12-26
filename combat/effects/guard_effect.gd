class_name GuardEffect
extends SkillEffect

@export var status: StatusDefinition = preload("res://content/statuses/guard.tres")

@export var reduction := 12
@export var reduction_scaling: AttributeScaling


func resolve(context: EffectContext) -> void:
	context.apply_status(status, reduction)


func relationships() -> Dictionary:
	return {&"produces": status.id}


func scalable_values() -> Array[Value]:
	return [Value.new(reduction, reduction_scaling, func(v: float): reduction = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if reduction < 0: errors.append("invalid guard parameter")
	return errors


func describe() -> String:
	return "Self −%d next hit" % reduction


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction}


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
