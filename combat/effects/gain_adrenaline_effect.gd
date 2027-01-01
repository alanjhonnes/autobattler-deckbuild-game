@tool
extends SkillEffect

@export var amount := 1

func describe() -> String:
	return "Gain %d adrenaline" % amount

func resolve(context: EffectContext) -> void:
	var unit := context.target()
	unit.adrenaline = mini(unit.adrenaline + amount, unit.max_adrenaline)
