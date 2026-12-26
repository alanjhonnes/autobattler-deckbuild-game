extends AICondition

@export_range(0, 100) var percent := 70

func matches(actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	return actor.health * 100 < actor.max_health * percent

func describe() -> String:
	return "Own HP < %d%%" % percent
