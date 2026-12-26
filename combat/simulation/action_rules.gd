class_name ActionRules
extends RefCounted


static func allowed(actor: CombatantState, slot: SkillSlotState, target: CombatantState) -> bool:
	return rejection(actor, slot, target).is_empty()


## Like ActionRuntime.check_activation, this query never pays or starts recovery.
## Queuing ignores only the waits managed by the simulation.
static func rejection(actor: CombatantState, slot: SkillSlotState, target: CombatantState, queuing := false) -> String:
	if actor == null or actor.health <= 0:
		return "Hero defeated"
	if slot == null or slot.definition == null:
		return "Skill unavailable"
	if not queuing and actor.action != null and slot.definition.timing != SkillDefinition.Timing.INSTANT:
		return "Already acting"
	if not slot.is_ready():
		return "Skill on cooldown"
	if target == null or target.health <= 0:
		return "Target defeated"
	var skill := slot.definition
	if actor.definition.primary:
		var reason := skill.requirement(actor.definition.primary,actor.definition.secondary,actor.definition.equipment)
		if reason:
			return reason
	var targeting_reason := skill.targeting.rejection(actor, target, skill.targets_ally)
	if targeting_reason: return targeting_reason
	if not actor.can_pay(skill):
		return "Insufficient energy" if actor.energy < skill.energy_cost else "Insufficient adrenaline"
	for effect in skill.effects:
		var reason := effect.target_rejection(target)
		if reason: return reason
	if not is_finite(skill.cooldown) or skill.cooldown < 0 or not is_finite(skill.aftercast) or skill.aftercast < 0:
		return "Invalid timing"
	if skill.timing != SkillDefinition.Timing.INSTANT:
		var duration := actor.activation_time(skill)
		if not is_finite(duration) or duration <= 0:
			return "Invalid duration"
		if not queuing and not actor.delays.is_empty():
			return "Aftercast active"
	return ""
