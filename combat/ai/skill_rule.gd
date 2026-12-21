class_name SkillRule
extends Resource

@export var manual_only := false
@export var skill: SkillDefinition
@export var avoid_status: StringName
@export var interrupt_charge := false
@export var lowest_health := false
@export_range(0.0, 1.0) var max_health_ratio := 1.0


func matches(target: CombatantState) -> bool:
	if target.health_ratio() > max_health_ratio:
		return false
	if not avoid_status.is_empty() and target.has_status(avoid_status):
		return false
	return not interrupt_charge or (target.action != null and target.action.skill.timing == SkillDefinition.Timing.CAST)
