@tool
class_name InterruptActivationEffect
extends SkillEffect


@export var on_interrupt: Array[SkillEffect] = []

func children() -> Array[SkillEffect]:
	return on_interrupt

func resolve(context: EffectContext) -> void:
	if not context.interrupt(): return
	for effect in on_interrupt:
		if context.participants_alive() and effect.can_target(context.target()): effect.resolve(context)


func summary() -> String:
	return "Interrupts a charged attack"

func describe() -> String:
	var text := summary()
	for payload in on_interrupt:
		if payload and payload.describe(): text += ". On success: " + payload.describe()
	return text


func glossary() -> String:
	return "Interrupt before the target finishes casting. Its skill goes on cooldown."
