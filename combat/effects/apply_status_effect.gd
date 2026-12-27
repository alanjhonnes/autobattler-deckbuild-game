class_name ApplyStatusEffect
extends SkillEffect

@export var status: StatusDefinition


func relationships() -> Dictionary:
	return {&"produces": status.id}


func resolve(context: EffectContext) -> void:
	context.apply_status(status)


func describe() -> String:
	var modifiers := status.multiplier_summary(1)
	if status.category == StatusDefinition.Category.AILMENT and modifiers:
		return "%s for %ss (%s per stack)" % [status.title,String.num(status.duration,2).trim_suffix(".0"),modifiers]
	return "Apply " + status.title


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
