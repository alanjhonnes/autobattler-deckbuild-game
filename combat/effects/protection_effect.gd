class_name ProtectionEffect
extends SkillEffect

@export_range(1, 100) var reduction := 6
@export_range(0.1, 60.0) var duration := 6.0


func resolve(context: EffectContext) -> void:
	context.protect(reduction, duration)


func relationships() -> Dictionary:
	return {&"produces": &"Aegis"}
