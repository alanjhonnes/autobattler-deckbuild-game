class_name AdvanceCooldownsEffect
extends SkillEffect

@export var seconds := 1

func display_amount() -> int:
	return seconds

func resolve(context: EffectContext) -> void:
	if context.trigger_result is StatusInstance:
		context.advance_other_cooldowns(context.trigger_result,seconds)
