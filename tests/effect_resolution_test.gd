extends RefCounted

class EvadeOnce extends StatusBehavior:
	func react(hook: CombatReaction.Hook, context: EffectContext, status: StatusInstance, owner_id: int, result: Variant) -> void:
		if hook == CombatReaction.Hook.HIT_ATTEMPT and context.target_id() == owner_id:
			result.landed = false
			context.remove_status(status)

func run(t) -> bool:
	var rule := AttributeScaling.new()
	rule.weights = {&"Strength": 1.0}
	var hit := DamageEffect.new()
	hit.weapon_percent = 125
	hit.amount_parameter.scaling = rule
	var heal := HealEffect.new()
	heal.amount = 15
	heal.amount_parameter.scaling = rule
	var poison := DamageOverTimeEffect.new()
	poison.status = preload("res://content/statuses/poison.tres")
	poison.stack_count_parameter.scaling = rule
	var skill := SkillDefinition.new()
	skill.effects = [hit, heal, poison]
	skill.tune({&"Strength": 1})
	t.check(hit.weapon_percent == 137.5 and hit.damage_for(200) == 275, "coefficient retains fractional precision")
	t.check(heal.amount == 17 and poison.stack_count == 1 and poison.strength() == 10, "integer potency rounds once")
	t.check(skill.all_scalings().size() == 3 and skill.scaling_description().contains("137.5%"), "scaling metadata follows tuned values")
	rule.gain = -1
	hit.tune({&"Strength": 1})
	t.check(hit.damage_for(200) == 0 and hit.describe_for(200).contains("0% weapon damage"), "zero coefficient stays weapon-based")

	var sim: BattleSimulation = t.battle()
	var target := sim.state.units[0]
	var context := EffectContext.new(0, sim.state.units[3], target, skill, sim.events)
	var evade := StatusDefinition.flag(&"evade")
	evade.behaviors.append(EvadeOnce.new())
	target.apply_status(evade, target.id)
	var before := target.health
	var miss := context.hit(100, 0, &"")
	t.check(not miss.landed and target.health == before and not target.has_status(evade.id), "status can prevent a hit and remove itself")
	target.health = 10
	context.protect(10, 5)
	context.guard(15)
	var result := context.hit(100, 20, &"")
	var event := sim.events[sim.events.size() - 2]
	t.check(result.landed and result.blocked == 25 and result.armor_prevented == 45, "protection and guard precede 90 armor")
	t.check(result.amount == 10 and result.overkill == 40 and context.damage == 10, "only health lost counts as damage")
	t.check(event.raw_damage == 120 and event.raw_damage == event.amount + event.overkill + event.blocked + event.armor_prevented, "damage breakdown reconciles")
	result.mitigations[0].amount = 999
	t.check(event.mitigations[0].amount == 10 and event.guard_used and event.guard_blocked == 15, "history snapshots ordered mitigation")
	return true
