class_name ApplyStatusEffect
extends SkillEffect

@export var status: StringName


func relationships() -> Dictionary:
	return {&"produces": status}


func resolve(context: EffectContext) -> void:
	context.apply_status(status)
