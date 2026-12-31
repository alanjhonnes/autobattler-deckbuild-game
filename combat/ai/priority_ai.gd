class_name PriorityAI
extends RefCounted

var _fallback := SkillRule.new()

class Choice:
	var slot: SkillSlotState
	var target: CombatantState

	func _init(selected: SkillSlotState, recipient: CombatantState) -> void:
		slot = selected
		target = recipient


func choose(actor: CombatantState, state: BattleState) -> Choice:
	var rules := actor.definition.priorities
	for i in actor.loadout.slots.size():
		var slot := actor.loadout.get_slot(i)
		if not slot.is_ready(): continue
		if (actor.action or actor.delays) and slot.definition.timing != SkillDefinition.Timing.INSTANT:
			continue
		var rule := rules[i] if i < rules.size() else null
		if rule and rule.manual_only:
			continue
		var target := _select(actor, state, slot, rule)
		if target:
			return Choice.new(slot, target)
	return null


func _select(actor: CombatantState, state: BattleState, slot: SkillSlotState, rule: SkillRule) -> CombatantState:
	var preferences := rule if rule else _fallback
	var best: CombatantState
	for candidate in state.units:
		if candidate.health <= 0 or slot.definition.targeting.rejection(actor,candidate,slot.definition.targets_ally):
			continue
		if not preferences.matches(actor,candidate,state,slot) or not ActionRules.allowed(actor,slot,candidate):
			continue
		if preferences.prefers(actor, candidate, best, state):
			best = candidate
	return best
