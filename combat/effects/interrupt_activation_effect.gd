class_name InterruptActivationEffect
extends SkillEffect


func resolve(context: EffectContext) -> void:
	context.interrupt()
