extends RefCounted


func run(t) -> bool:
	var sim: BattleSimulation = t.battle()
	var front := sim.state.units[0]
	var ranger := sim.state.units[1]
	var cleric := sim.state.units[2]
	var enemy := sim.state.units[3]
	var ai := PriorityAI.new()
	var choice := ai.choose(cleric, sim.state)
	t.check(choice.target == front and choice.slot.definition.id == &"aegis", "protect front at full health")
	t.check(not sim.start(cleric, cleric.loadout.get_slot(1), front) and cleric.energy == 65, "skip clean ally before payment")
	t.check(not sim.start(cleric, cleric.loadout.get_slot(0), enemy), "cannot heal enemy")
	front.health = 95
	ranger.health = 80
	choice = ai.choose(cleric, sim.state)
	t.check(choice.target == front and choice.slot.definition.id == &"heal", "rank by fraction")
	cleric.health = 70
	t.check(ai.choose(cleric, sim.state).target == front, "formation breaks ties")
	cleric.health = 69
	t.check(ai.choose(cleric, sim.state).target == cleric, "can self heal")
	var ctx := EffectContext.new(0, cleric, front, choice.slot.definition, sim.events)
	front.health = front.definition.max_health - 2
	ctx.heal(30)
	t.check(front.health == front.definition.max_health and sim.events.back().amount == 2, "cap actual healing")
	front.health = 0
	ctx.heal(30)
	t.check(front.health == 0, "no resurrection")

	var duel: BattleSimulation = t.duel(enemy.definition.basic_attack)
	var ally := duel.state.units[0]
	ctx = EffectContext.new(0, duel.state.units[1], ally, enemy.definition.basic_attack, duel.events)
	ctx.apply_status(preload("res://content/statuses/mark.tres"),0,0.5)
	ctx.protect(6, 1.5)
	ctx.hit(10, 0, &"")
	t.check(duel.events.back().amount == 4 and duel.events.back().blocked == 6, "direct protection")
	ctx.poison(3, 2)
	ctx.poison(5, 1)
	ctx.poison(7, 1)
	ctx.cleanse(2)
	t.check(ally.in_category(StatusDefinition.Category.AILMENT).size() == 2 and ally.in_category(StatusDefinition.Category.AILMENT)[1].potency == 3, "remove newest stacks first")
	t.check(ally.has_status(&"Mark") and ally.has_status(&"Aegis"), "preserve other effects")
	var hp := ally.health
	duel.advance(0.5)
	ctx.poison(2, 1)
	duel.advance(0.5)
	t.check(ally.health == hp - 5 and ally.has_status(&"Aegis"), "staggered Poison joins the next tick through protection")
	duel.advance(0.5)
	t.check(ally.health == hp - 5 and ally.in_category(StatusDefinition.Category.AILMENT).size() == 1 and not ally.has_status(&"Aegis"), "independent expiry")
	duel.advance(0.5)
	t.check(ally.health == hp - 8 and not ally.has_status(&"Poison"), "final poison tick")
	ally.health = 1
	ctx.poison(3, 1)
	duel.advance(1)
	t.check(duel.state.outcome == "Defeat" and ally.health == 0, "poison can finish a battle")

	sim = t.battle()
	sim.advance(60)
	var seen := {}
	for event in sim.events:
		if event.actor_id == 2 and event.amount > 0:
			seen[event.kind] = true
	for kind in [&"protect", &"heal", &"cleanse"]:
		t.check(seen.has(kind), "default Cleric uses " + str(kind))
	var setup = preload("res://party/party_setup.gd").new(t.ENCOUNTER)
	for hero in ["Warrior", "Ranger", "Cleric"]:
		for reverse in [false, true]:
			setup.reset()
			setup.formation.erase(hero)
			if reverse:
				setup.formation.reverse()
			setup.formation.push_front(hero)
			sim = BattleSimulation.new(setup.snapshot(), PriorityAI.new())
			sim.step()
			var healer := sim.state.units[setup.formation.find("Cleric")]
			t.check(healer.action.target_id == 0 and sim.state.units[3].action.target_id == 0, "protect exposed hero")
			sim.advance(90)
			t.check(not sim.state.outcome.is_empty(), "formation finishes")
	return true
