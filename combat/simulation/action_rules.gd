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
	if not queuing and actor.action != null:
		return "Already acting"
	if not slot.is_ready():
		return "Skill on cooldown"
	if target == null or target.health <= 0:
		return "Target defeated"
	var skill := slot.definition
	if actor.definition.primary:
		var reason := skill.requirement(actor.definition.primary,actor.definition.secondary,actor.definition.equipped_weapon)
		if reason:
			return reason
	if skill.targets_ally != (actor.hostile == target.hostile):
		return "Choose an ally" if skill.targets_ally else "Choose an enemy"
	if skill.pattern == SkillDefinition.Pattern.SELF and actor != target:
		return "Self only"
	if not actor.can_pay(skill):
		return "Insufficient energy" if actor.energy < skill.energy_cost else "Insufficient adrenaline"
	for effect in skill.effects:
		if not effect.can_target(target):
			return "No ailments to cleanse" if effect is CleanseEffect else "Invalid target"
	if not is_finite(skill.cooldown) or skill.cooldown < 0 or not is_finite(skill.aftercast) or skill.aftercast < 0:
		return "Invalid timing"
	if skill.timing != SkillDefinition.Timing.INSTANT:
		var duration := skill.duration(actor.definition)
		if not is_finite(duration) or duration <= 0:
			return "Invalid duration"
		if not queuing and not actor.delays.is_empty():
			return "Aftercast active"
	return ""
