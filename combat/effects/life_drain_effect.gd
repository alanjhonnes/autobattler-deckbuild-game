extends DamageEffect

## Use the resolved hit so shields and overkill cannot generate extra healing.
func resolve(context: EffectContext) -> void:
	super.resolve(context)
	if context.last_hit.amount > 0:
		context.heal_actor(roundi(context.last_hit.amount * .5))


func describe() -> String:
	return super.describe() + " · Heal self for 50% of damage dealt"
