class_name HealthCondition
extends AICondition
@export_range(0, 1) var maximum := 1.0
func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return target.health_ratio() <= maximum
func describe() -> String:
	return "HP at ≤ %.0f%%" % (maximum * 100)


func validate() -> PackedStringArray:
	return PackedStringArray(["invalid AI health threshold"]) if not is_finite(maximum) or maximum < 0 or maximum > 1 else PackedStringArray()
