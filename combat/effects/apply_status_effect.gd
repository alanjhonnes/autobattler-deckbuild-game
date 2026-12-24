class_name ApplyStatusEffect
extends SkillEffect

@export var status: StatusDefinition


func relationships() -> Dictionary:
	return {&"produces": status.id}


func resolve(context: EffectContext) -> void:
	context.apply_status(status)


func describe() -> String:
	return "Apply " + status.title


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
