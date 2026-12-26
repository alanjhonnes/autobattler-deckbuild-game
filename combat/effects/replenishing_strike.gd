extends HealEffect

func resolve(context: EffectContext) -> void:
	context.basic_hit()
	if context.damage > 0:
		context.heal_actor(amount)

func describe_for(attack: float) -> String:
	return "100%% weapon damage (%d damage) · %s" % [roundi(attack), _healing_text()]

func describe() -> String:
	return "100% weapon damage · " + _healing_text()

func _healing_text() -> String:
	return "Heal self for %d HP on a damaging hit" % amount
