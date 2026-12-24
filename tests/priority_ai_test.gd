extends RefCounted


func run(t) -> bool:
	var data := CombatantDefinition.new()
	data.basic_attack = load("res://content/skills/basic_attack.tres")
	for id in ["mark", "execute"]:
		var rule := SkillRule.new()
		rule.skill = load("res://content/skills/" + id + ".tres")
		data.priorities.append(rule)
	var ai := PriorityAI.new()
	var sim: BattleSimulation = t.battle()
	var target := sim.state.units[3]
	for expected in [&"mark", &"execute"]:
		var actor := CombatantState.new(data, 0, false)
		actor.adrenaline = 1
		for i in 2:
			t.check(ai.choose(actor, sim.state).slot.definition.id == expected, "priority order")
		t.check(actor.energy == 50 and actor.adrenaline == 1 and actor.action == null and sim.events.is_empty(), "pure selection")
		for slot in actor.loadout.slots:
			slot.start_cooldown()
		t.check(ai.choose(actor, sim.state).slot.definition.id == &"basic_attack", "cooldown fallback")
		t.check(not ActionRules.allowed(actor, actor.loadout.slots.back(), actor), "invalid target")
		data.priorities.reverse()
	target.apply_status(StatusDefinition.flag(&"Mark"), target.id)
	t.check(ai.choose(sim.state.units[1], sim.state).slot.definition.id == &"basic_attack", "avoid marked target")
	sim.state.units[0].health = 0
	sim.step()
	t.check(target.action.target_id == 1, "front defeat redirects enemy")
	return true
