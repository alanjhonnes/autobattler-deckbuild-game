extends RefCounted


func run(t) -> bool:
	for manual in [true, false]:
		_test_instant_during_cast(t, manual)
	var basic := preload("res://content/skills/basic_attack.tres")
	var basic_sim: BattleSimulation = t.duel(basic)
	var attacker := basic_sim.state.units[0]
	var victim := basic_sim.state.units[1]
	for expected in [1, 2, 3, 3]:
		t.check(basic_sim.start(attacker, attacker.loadout.slots[0], victim), "start authored basic attack")
		basic_sim.advance(2)
		t.check(attacker.adrenaline == expected, "basic attack awards adrenaline up to cap")
	var game := preload("res://expedition/run.gd").new()
	game.start(17,32,0,[],"Warrior")
	var auto := BattleSimulation.new(game.battle(1), PriorityAI.new())
	auto.advance(8)
	t.check(auto.state.units[0].adrenaline > 0, "automatic Expedition attacks build adrenaline")
	var skill := SkillDefinition.new()
	skill.timing = SkillDefinition.Timing.CAST
	skill.type_flags = SkillTypeRegistry.bit(&"spell")
	skill.energy_cost = 8
	skill.adrenaline_cost = 1
	skill.cooldown = 2
	skill.aftercast = 0.5
	skill.effects = [DamageEffect.new()]
	for offset in [-1, 0, 1]:
		var sim: BattleSimulation = t.duel(skill)
		var caster := sim.state.units[0]
		var enemy := sim.state.units[1]
		var slot := caster.loadout.get_slot(0)
		t.check(not sim.start(caster, slot, enemy) and caster.energy == 50, "no partial payment")
		caster.adrenaline = 1
		t.check(sim.start(caster, slot, enemy) and caster.energy == 42 and caster.adrenaline == 0, "pay once")
		t.check(slot.is_ready() and not sim.start(caster, slot, enemy), "busy while winding up")
		var at: int = caster.action.due + offset
		for i in at:
			sim.step()
		var interrupt := EffectContext.new(sim.state.tick, enemy, caster, skill, sim.events)
		InterruptActivationEffect.new().resolve(interrupt)
		t.check(caster.energy < 45 and caster.action == null, "spent costs retained")
		if offset < 0:
			t.check(caster.delays.is_empty() and slot.remaining == 120 and enemy.health == 150, "early interrupt")
		else:
			t.check(caster.delays.size() == 1 and enemy.health == 140 and slot.remaining == 120 - offset, "late interrupt cannot undo cast")
	# Resolve an instant during a separate delay and keep both timers.
	var instant := SkillDefinition.new()
	instant.timing = SkillDefinition.Timing.INSTANT
	instant.aftercast = 0.25
	instant.energy_cost = 2
	var battle: BattleSimulation = t.duel(instant)
	var actor := battle.state.units[0]
	var target := battle.state.units[1]
	actor.delays.append(AftercastState.new(30))
	var timed := SkillDefinition.new()
	timed.type_flags = SkillTypeRegistry.bit(&"attack")
	timed.adrenaline_cost = 1
	timed.effects = [DamageEffect.new(), DamageEffect.new()]
	var weapon := SkillSlotState.new(timed)
	actor.loadout.slots.append(weapon)
	actor.adrenaline = 1
	t.check(not battle.start(actor, weapon, target), "timed skill blocked")
	t.check(battle.start(actor, actor.loadout.get_slot(0), target) and actor.delays.size() == 2 and actor.energy == 48, "instant during delay")
	battle.advance(0.25)
	t.check(actor.delays.size() == 1 and not battle.start(actor, weapon, target), "longer delay remains")
	battle.advance(0.25)
	t.check(battle.start(actor, weapon, target) and actor.adrenaline == 0, "adrenaline only")
	battle.advance(2)
	t.check(actor.adrenaline == 1 and target.health == 130, "one reward per action")
	# The interrupter occupies the first slot, so its action is processed first.
	for offset in [-1, 0, 1]:
		var sim: BattleSimulation = t.duel(skill)
		var shooter := sim.state.units[0]
		var caster := sim.state.units[1]
		caster.loadout.get_slot(0).binding_id = &"spell_slot"
		caster.adrenaline = 1
		var disrupt := SkillDefinition.new()
		disrupt.timing = SkillDefinition.Timing.CAST
		disrupt.cast_time = (60.0 + offset) / BattleState.HZ
		disrupt.effects = [InterruptActivationEffect.new()]
		var slot := SkillSlotState.new(disrupt)
		shooter.loadout.slots.append(slot)
		t.check(sim.start(shooter, slot, caster) and sim.start(caster, caster.loadout.get_slot(0), shooter), "concurrent casts")
		sim.advance(1.1)
		t.check(shooter.health == (150 if offset < 0 else 140), "same-tick completion beats interrupt")
		t.check(caster.adrenaline == 0, "spells and cancellations grant no adrenaline")
	return true


func _test_instant_during_cast(t, manual: bool) -> void:
	var cast := SkillDefinition.new()
	cast.timing = SkillDefinition.Timing.CAST
	cast.cast_time = 1.0
	cast.cooldown = 3.0
	cast.effects = [DamageEffect.new()]
	var instant := SkillDefinition.new()
	instant.timing = SkillDefinition.Timing.INSTANT
	instant.energy_cost = 5
	instant.cooldown = 2.0
	instant.aftercast = 1.5
	instant.effects = [DamageEffect.new()]
	var rule := SkillRule.new()
	rule.skill = instant
	rule.manual_only = manual
	var encounter := EncounterDefinition.new()
	var hero := CombatantDefinition.new()
	hero.basic_attack = cast
	hero.priorities.append(rule)
	encounter.party.append(hero)
	var enemy := CombatantDefinition.new()
	enemy.basic_attack = cast
	encounter.enemies.append(enemy)
	var sim := BattleSimulation.new(encounter, PriorityAI.new())
	var caster := sim.state.units[0]
	var target := sim.state.units[1]
	var slot := caster.loadout.get_slot(0)
	t.check(sim.start(caster, caster.loadout.get_slot(1), target), "begin timed cast")
	var original := caster.action
	if manual:
		t.check(sim.queue_skill(0, 0, 1).is_empty(), "order instant mid-cast")
	sim.step()
	t.check(caster.action == original and original.due == 60 and original.target_id == 1, "cast continues unchanged")
	t.check(caster.pending == null and target.health == 140 and caster.energy == 45, "instant resolves and pays immediately")
	t.check(slot.remaining == 120 and original.slot.is_ready(), "only instant enters cooldown")
	t.check(not sim.start(caster, slot, target), "instant cannot bypass its own cooldown")
	for i in 58:
		sim.step()
	t.check(target.health == 140 and caster.action == original, "cast still pending before deadline")
	sim.step()
	t.check(target.health == 130 and original.slot.remaining == 180 and caster.action == null, "cast resolves on time during instant aftercast")
