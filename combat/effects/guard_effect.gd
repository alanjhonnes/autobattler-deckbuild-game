class_name GuardEffect
extends SkillEffect

@export var reduction := 12


func resolve(context: EffectContext) -> void:
	context.guard(reduction)


func relationships() -> Dictionary:
	return {&"produces": &"Guard"}
