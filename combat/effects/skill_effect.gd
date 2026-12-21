@abstract
class_name SkillEffect
extends Resource

@abstract func resolve(context: EffectContext) -> void


func can_target(_target: CombatantState) -> bool:
	return true


func relationships() -> Dictionary:
	return {}
