@tool
class_name FrontCondition
extends AICondition
func matches(actor: CombatantState, target: CombatantState, state: BattleState) -> bool:
	return target == state.first_living(actor.hostile)
func describe() -> String:
	return "Front ally"
