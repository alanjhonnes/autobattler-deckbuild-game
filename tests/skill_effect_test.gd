extends RefCounted


class Probe extends SkillEffect:
	func resolve(context: EffectContext) -> void:
		if context.has_status(&"Burning"):
			context.apply_status(StatusDefinition.flag(&"Ordered"))


func run(t) -> bool:
	var sim: BattleSimulation = t.battle()
	var units := sim.state.units
	var target := units[3]
	var mark := units[1].loadout.get_slot(0).definition
	var execute := units[0].loadout.get_slot(0).definition
	var context := EffectContext.new(0, units[1], target, mark, sim.events)
	for i in 2:
		mark.effects[0].resolve(context)
	t.check(target.statuses.size() == 2 and mark.relationships()[&"produces"] == [&"Mark"], "independent Marks")
	units[1].apply_status(StatusDefinition.flag(&"Mark"), units[1].id)
	context = EffectContext.new(1, units[0], target, execute, sim.events)
	for i in 2:
		execute.effects[0].resolve(context)
	t.check(execute.relationships().has(&"consumes") and units[1].has_status(&"Mark"), "only consume on target")
	t.check(sim.events.size() == 4 and sim.events[2].bonus > 0 and sim.events[3].bonus == 0, "one hit per Execute, one bonus")
	t.check(sim.events[2].amount == roundi(1.2 * (sim.events[3].amount + sim.events[2].bonus)), "combined damage")
	var burn := ApplyStatusEffect.new()
	burn.status = StatusDefinition.flag(&"Burning")
	var cinder := DamageEffect.new()
	cinder.bonus_status = burn.status
	cinder.bonus = 5
	var skill := SkillDefinition.new()
	skill.timing = SkillDefinition.Timing.INSTANT
	skill.effects = [burn, Probe.new(), cinder, cinder]
	sim = t.duel(skill)
	target = sim.state.units[1]
	var user := sim.state.units[0]
	sim.start(user, user.loadout.get_slot(0), target)
	t.check(target.has_status(&"Ordered"), "authored effect order")
	t.check(skill.relationships().has(&"exploits") and target.has_status(&"Burning") and target.health == 120, "two enhanced hits preserve Burning")
	var shot: SkillDefinition = load("res://tests/fixtures/marked_shot.tres")
	sim = t.duel(shot)
	user = sim.state.units[0]
	target = sim.state.units[1]
	t.check(sim.start(user, user.loadout.get_slot(0), target), "start saved free skill")
	sim.advance(2)
	t.check(sim.events.size() == 3 and sim.events[1].kind == &"hit" and sim.events[2].kind == BattleEvent.APPLY_STACK, "saved effect order")
	t.check(target.health == 138 and target.has_status(&"Mark"), "saved effects applied")
	return true
