class_name MissingStatusCondition
extends AICondition
@export var status: StatusDefinition
func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return not target.has_status(status.id)
func describe() -> String:
	return "Avoid existing " + status.title


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
