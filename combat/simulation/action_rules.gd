class_name ActionRules
extends RefCounted

## Preview returns the same snapshot used for commitment. No RNG, payment or consumption.
static func preview(actor: CombatantState, slot: SkillSlotState, proposed: EmpowermentDefinition = null) -> ActionEligibility:
	var q := ActionEligibility.new()
	if not actor or not slot or not slot.definition: return q.reject("Skill unavailable")
	var skill := slot.definition
	var basic := slot.binding_id == &"basic"
	q.tags = slot.tags()
	q.modifiers = EmpowermentRuntime.preview(actor, q.tags, basic)
	if proposed: q.modifiers.include_bonuses(proposed.bonuses)
	var energy := skill.energy_cost_parameter
	var adrenaline := skill.adrenaline_cost_parameter
	q.energy = energy.integer(q.modifiers.apply(EmpowermentModifier.Stat.ENERGY, energy.for_caster(actor)))
	q.adrenaline = adrenaline.integer(q.modifiers.apply(EmpowermentModifier.Stat.ADRENALINE, adrenaline.for_caster(actor)))
	var seconds := skill.cast_time_parameter.for_caster(actor)
	q.duration = q.modifiers.duration(actor.stats.activation_time(skill,seconds))
	if skill.cast_time_parameter.formula and skill.timing == SkillDefinition.Timing.CAST:
		q.duration = maxf(1.0 / BattleState.HZ, q.duration)
	if actor.health <= 0: return q.reject("Hero defeated", ActionEligibility.Failure.DEFEATED)
	if actor.is_stunned(): return q.reject("Stunned", ActionEligibility.Failure.BUSY)
	if not slot.is_ready(): return q.reject("Skill on cooldown", ActionEligibility.Failure.COOLDOWN)
	if actor.definition.primary:
		var requirement := skill.requirement(actor.definition.primary, actor.definition.secondary, actor.definition.equipment)
		if requirement: return q.reject(requirement, ActionEligibility.Failure.REQUIREMENT)
	if skill.energy_cost < 0 or skill.adrenaline_cost < 0: return q.reject("Invalid cost")
	if not actor.unlimited_resources:
		if actor.energy < q.energy: return q.reject("Insufficient energy", ActionEligibility.Failure.ENERGY)
		if actor.adrenaline < q.adrenaline: return q.reject("Insufficient adrenaline", ActionEligibility.Failure.ADRENALINE)
	if not is_finite(skill.cooldown) or skill.cooldown < 0 or not is_finite(skill.aftercast) or skill.aftercast < 0:
		return q.reject("Invalid timing")
	if skill.timing != SkillDefinition.Timing.INSTANT and (not is_finite(q.duration) or q.duration <= 0):
		return q.reject("Invalid duration")
	return q

## The command bar may queue while busy but needs at least one legal anchor.
static func command(actor: CombatantState, slot: SkillSlotState) -> ActionEligibility:
	var q := preview(actor,slot)
	if not q.allowed(): return q
	if actor.action and actor.action.slot == slot:
		return q.reject("Skill already active",ActionEligibility.Failure.BUSY)
	var skill := slot.definition
	for id in actor.battle.living(actor.hostile if skill.targets_ally else not actor.hostile):
		var target := actor.battle.unit(id)
		if skill.targeting.rejection(actor,target,skill.targets_ally): continue
		q = check(actor,slot,target,true)
		if q.allowed(): return q
	if not q.allowed(): return q
	return q.reject("No living recipients",ActionEligibility.Failure.TARGET)

static func check(actor: CombatantState, slot: SkillSlotState, target: CombatantState, queuing := false, proposed: EmpowermentDefinition = null) -> ActionEligibility:
	var q := preview(actor,slot,proposed)
	if not q.allowed(): return q
	var skill := slot.definition
	if not queuing and skill.timing != SkillDefinition.Timing.INSTANT:
		if actor.action: return q.reject("Already acting", ActionEligibility.Failure.BUSY)
		if actor.delays: return q.reject("Aftercast active", ActionEligibility.Failure.AFTERCAST)
	if not target or target.health <= 0: return q.reject("Target defeated", ActionEligibility.Failure.TARGET)
	var reason := skill.targeting.rejection(actor,target,skill.targets_ally)
	if reason: return q.reject(reason, ActionEligibility.Failure.TARGET)
	if skill.activation_requirement and not skill.activation_requirement.matches(actor,target):
		return q.reject("Requires " + skill.activation_requirement.describe(),ActionEligibility.Failure.REQUIREMENT)
	q.anchor = target
	if actor.battle:
		q.recipients = actor.battle.recipients(skill.targeting,actor,target,skill.targets_ally)
	else:
		q.recipients.append(target.id)
	if q.recipients.is_empty(): return q.reject("No living recipients",ActionEligibility.Failure.TARGET)
	for effect in skill.effects:
		reason = effect.rejection_for(actor,target)
		if not reason: continue
		for id in q.recipients:
			if id != target.id and effect.rejection_for(actor,actor.battle.unit(id)).is_empty():
				reason = ""
				break
		if reason: return q.reject(reason, ActionEligibility.Failure.REQUIREMENT)
	return q

static func allowed(actor: CombatantState, slot: SkillSlotState, target: CombatantState) -> bool:
	if not actor or not slot or not slot.definition or not slot.is_ready() or not target or target.health <= 0: return false
	if actor.hostile == target.hostile and not slot.definition.targets_ally: return false
	if actor.hostile != target.hostile and slot.definition.targets_ally: return false
	return check(actor,slot,target).allowed()

static func rejection(actor: CombatantState, slot: SkillSlotState, target: CombatantState, queuing := false) -> String:
	return check(actor,slot,target,queuing).reason
