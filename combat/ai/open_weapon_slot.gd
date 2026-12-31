extends AICondition

@export var slot: StringName

func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	for stack in target.statuses:
		if stack.weapon_slot() == slot: return false
	return true

func describe() -> String:
	return "No active " + String(slot)
