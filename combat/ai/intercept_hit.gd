@tool
extends AICondition

## Hold protection for a hit that will land during the effect, or an injured ally.
@export var duration := 5.0
@export_range(0,1) var injured := 0.8

func matches_slot(actor: CombatantState, target: CombatantState, state: BattleState, slot: SkillSlotState) -> bool:
	if target.health_ratio() <= injured: return true
	var delay := ActionRules.preview(actor,slot).duration if slot else 0.0
	var ready := state.tick + BattleState.ticks(delay)
	for unit in state.units:
		var action := unit.action
		if not action or unit.hostile == target.hostile or target.id not in action.target_ids: continue
		if action.due <= ready or action.due >= ready + BattleState.ticks(duration): continue
		for effect in action.skill.all_effects():
			if effect.produces_hit(): return true
	return false

func matches(actor: CombatantState, target: CombatantState, state: BattleState) -> bool:
	return matches_slot(actor,target,state,null)

func describe() -> String:
	return "Incoming direct hit within protection window or HP ≤ %d%%" % roundi(injured*100)
