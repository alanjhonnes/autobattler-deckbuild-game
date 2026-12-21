class_name PriorityAI
extends RefCounted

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
		var rule := rules[i] if i < rules.size() else null
		if rule and rule.manual_only:
			continue
		var target := _select(actor, state, slot, rule)
		if target:
			return Choice.new(slot, target)
	return null


func _select(actor: CombatantState, state: BattleState, slot: SkillSlotState, rule: SkillRule) -> CombatantState:
	var skill := slot.definition
	var best: CombatantState
	for candidate in state.units:
		if skill.pattern == SkillDefinition.Pattern.REAR and not state.is_rear(candidate):
			continue
		if not ActionRules.allowed(actor, slot, candidate) or (rule and not rule.matches(candidate)):
			continue
		if not actor.hostile and not skill.targets_ally and candidate.id == state.focus_id:
			return candidate
		if best == null or (rule and rule.lowest_health and candidate.health_ratio() < best.health_ratio()):
			best = candidate
		# Front-only support cannot spill onto the rear when the front is protected.
		if skill.targets_ally and (not rule or not rule.lowest_health) and skill.pattern == SkillDefinition.Pattern.SINGLE:
			return candidate if candidate == state.first_living(actor.hostile) else null
	return best
