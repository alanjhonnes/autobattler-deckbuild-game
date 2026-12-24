extends SkillEffect

@export var amount := 5

func resolve(context: EffectContext) -> void:
	context.heal_actor(amount)

func describe() -> String:
	return "Recover %d HP on a landed hit" % amount

func validate() -> PackedStringArray:
	return PackedStringArray(["recovery amount must be positive"]) if amount <= 0 else PackedStringArray()
