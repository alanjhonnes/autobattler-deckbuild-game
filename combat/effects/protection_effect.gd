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


func tune(ranks: Dictionary) -> void:
	if reduction_scaling: reduction = reduction_scaling.apply(reduction, ranks)


func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	if reduction_scaling: parts.append(reduction_scaling.describe(reduction))
	return parts


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if reduction < 0 or not is_finite(duration) or duration <= 0: errors.append("invalid protection parameter")
	if reduction_scaling and not reduction_scaling.valid(): errors.append("invalid reduction scaling")
	return errors


func describe() -> String:
	return "−%d per hit for %.1fs" % [reduction, duration]


func parameters() -> Dictionary:
	return {Parameter.REDUCTION: reduction}


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]


func scaling_rules() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if reduction_scaling: result.append(reduction_scaling)
	return result
