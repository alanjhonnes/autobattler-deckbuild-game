@tool
class_name CombatConditionAdapter
extends AICondition

@export var condition: CombatCondition

func matches(actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return condition.matches(actor,target)

func validate() -> PackedStringArray:
	if not condition or not condition.valid(): return PackedStringArray(["Invalid AI combat condition"])
	return PackedStringArray()

func describe() -> String:
	return "Auto if " + condition.describe()

func referenced_statuses() -> Array[StatusDefinition]:
	if condition: return preload("res://combat/definitions/status_usage.gd").condition_statuses(condition)
	return []
