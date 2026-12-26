extends AICondition

func matches(actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	return actor.in_category(StatusDefinition.Category.STANCE).is_empty()

func describe() -> String:
	return "When no stance is active"
