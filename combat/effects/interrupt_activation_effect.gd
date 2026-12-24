class_name InterruptActivationEffect
extends SkillEffect


func resolve(context: EffectContext) -> void:
	context.interrupt()


func describe() -> String:
	return "Interrupts a charged attack"


func glossary() -> String:
	return "Interrupt before the target finishes casting. Its skill goes on cooldown."
