class_name CastingCondition
extends AICondition
func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return target.action != null and target.action.skill.timing == SkillDefinition.Timing.CAST
func describe() -> String:
	return "Interrupt a charged attack"
