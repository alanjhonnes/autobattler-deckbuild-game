@tool
class_name CastingCondition
extends AICondition
func matches(_actor: CombatantState, target: CombatantState, _state: BattleState) -> bool:
	return target.action != null and target.action.skill.timing == SkillDefinition.Timing.CAST
func matches_slot(actor: CombatantState, target: CombatantState, state: BattleState, slot: SkillSlotState) -> bool:
	if not matches(actor,target,state): return false
	if not slot: return true
	var preview := ActionRules.preview(actor,slot)
	return preview.allowed() and can_interrupt(target,state,preview.duration)

func can_interrupt(target: CombatantState, state: BattleState, duration: float, delay := 0) -> bool:
	# Interrupt rejects a target due this tick, even when we resolve first.
	return target.action != null and state.tick + delay + BattleState.ticks(duration) < target.action.due

func describe() -> String:
	return "Interrupt a charged attack"
