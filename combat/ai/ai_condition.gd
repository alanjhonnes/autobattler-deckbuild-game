@tool
class_name AICondition
extends Resource
func matches_slot(actor: CombatantState, target: CombatantState, state: BattleState, _slot: SkillSlotState) -> bool:
	return matches(actor,target,state)

func matches(_actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	return true
func describe() -> String:
	return ""


func validate() -> PackedStringArray:
	return PackedStringArray()

func referenced_statuses() -> Array[StatusDefinition]:
	return []
