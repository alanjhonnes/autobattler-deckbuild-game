@tool
extends AICondition

@export var slot: StringName

func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return target.status_index.exclusive(slot) == null

func describe() -> String:
	return "No active " + String(slot)
