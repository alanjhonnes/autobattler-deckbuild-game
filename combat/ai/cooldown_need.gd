@tool
extends AICondition

## Read the actual effect filters and project recharge through the cast.
func matches_slot(actor: CombatantState, target: CombatantState, _state: BattleState, slot: SkillSlotState) -> bool:
	if not slot: return true
	var delay := BattleState.ticks(ActionRules.preview(actor,slot).duration)
	var work := target.stats.cooldown_work(delay)
	var origin := slot.binding_id if actor == target else &""
	for effect in slot.definition.effects:
		if effect is AdvanceCooldownsEffect:
			for candidate in effect.matching(target,origin):
				var remaining: float = candidate.work_remaining - work
				if remaining > 0 and remaining >= effect.seconds * BattleState.HZ: return true
	return false

func describe() -> String:
	return "A matching cooldown can use the full reduction at resolution"
