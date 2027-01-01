@tool
extends AICondition

## Predict timer expiry without paying costs, consuming charges or simulating attacks.
@export var query: StatusQuery
@export var caster := false
@export var measure := StatusQuery.Measure.COUNT
@export var minimum := 1

func matches_slot(actor: CombatantState, target: CombatantState, _state: BattleState, slot: SkillSlotState) -> bool:
	var delay := BattleState.ticks(ActionRules.preview(actor,slot).duration) if slot else 0
	return query.read(actor,actor if caster else target,measure,delay) >= minimum

func matches(actor: CombatantState, target: CombatantState, state: BattleState) -> bool:
	return matches_slot(actor,target,state,null)

func validate() -> PackedStringArray:
	if not query or not query.valid() or minimum < 1 or measure not in StatusQuery.Measure.values():
		return PackedStringArray(["Invalid status window"])
	return PackedStringArray()

func referenced_statuses() -> Array[StatusDefinition]:
	if query and query.status: return [query.status]
	return []

func describe() -> String:
	var label := "distinct " if measure == StatusQuery.Measure.DISTINCT_STATUSES else ""
	if measure == StatusQuery.Measure.DISTINCT_TYPES: label = "distinct types of "
	return "At resolution, %s needs %d+ %s%s" % ["caster" if caster else "target",minimum,label,query.describe()]
