class_name AICondition
extends Resource
func matches(_actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	return true
func describe() -> String:
	return ""


func validate() -> PackedStringArray:
	return PackedStringArray()

func referenced_statuses() -> Array[StatusDefinition]:
	return []
