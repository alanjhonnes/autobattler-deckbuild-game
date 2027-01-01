@tool
class_name SkillRule
extends Resource
@export var manual_only := false
@export var skill: SkillDefinition
@export var conditions: Array[AICondition] = []
@export var rankings: Array[TargetRanking] = [TargetRanking.new()]
func matches(actor: CombatantState, target: CombatantState, state: BattleState, slot: SkillSlotState = null) -> bool:
	return unmet_condition(actor,target,state,slot) == null

func unmet_condition(actor: CombatantState, target: CombatantState, state: BattleState, slot: SkillSlotState) -> AICondition:
	for condition in conditions:
		if not condition.matches_slot(actor,target,state,slot):
			return condition
	return null

func prefers(actor: CombatantState, candidate: CombatantState, current: CombatantState, state: BattleState) -> bool:
	if current == null:
		return true
	for ranking in rankings:
		var next := ranking.score(actor, candidate, state)
		var previous := ranking.score(actor, current, state)
		if next != previous:
			return next > previous
	return false
func describe() -> String:
	var parts := PackedStringArray()
	for condition in conditions:
		parts.append(condition.describe())
	for ranking in rankings:
		if ranking.kind in [TargetRanking.Kind.HIGHEST_QUERY,TargetRanking.Kind.LOWEST_QUERY] and ranking.query:
			parts.append("Prefer " + ranking.query_label())
		if ranking.kind == TargetRanking.Kind.FASTEST_WEAPON: parts.append("Prefer faster weapons")
		if ranking.kind == TargetRanking.Kind.MISSING_STATUS and ranking.status:
			parts.append("Prefer targets without " + ranking.status.title)
	return " · ".join(parts)
