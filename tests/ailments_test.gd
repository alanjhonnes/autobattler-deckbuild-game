extends RefCounted

const Catalog = preload("res://content/catalog.tres")
const Stat = CombatStat.Type
const MARK = preload("res://content/statuses/mark.tres")
const BLEED = preload("res://content/statuses/bleed.tres")
const BURN = preload("res://content/statuses/burn.tres")
const BLIND = preload("res://content/statuses/blind.tres")
const FREEZE = preload("res://content/statuses/freeze.tres")
const IGNITE = preload("res://content/skills/ignite.tres")
const LACERATE = preload("res://content/skills/lacerate.tres")


func run(t) -> bool:
	for rule in [preload("res://content/ai/lacerate.tres"),preload("res://content/ai/ignite.tres"),
			preload("res://content/ai/blinding_shot.tres"),preload("res://content/ai/frostbolt.tres")]:
		t.check(rule in Catalog.collectibles and rule in Catalog.reserve,rule.skill.title + " available")
		for manual in [false,true]:
			_test_skill(t,rule,manual)
	for data in [BLEED,BURN,BLIND,FREEZE,MARK]:
		_test_stacks(t,data)
	_test_mark(t)
	_test_scaling(t)
	_test_enemy_poison_cooldowns(t)
	_test_rates(t)
	_test_combined_ticks(t)
	_test_fractional_expiry(t)
	_test_damage(t)
	_test_speed(t)
	_test_misses(t)
	return true


func _test_skill(t, rule: SkillRule, manual: bool) -> void:
	var hero := CombatantDefinition.new()
	hero.primary = rule.skill.profession
	hero.basic_attack = preload("res://content/skills/basic_attack.tres")
	hero.priorities = [rule]
	var enemy := CombatantDefinition.new()
	enemy.basic_attack = hero.basic_attack
	var encounter := EncounterDefinition.new()
	encounter.party = [hero]
	encounter.enemies = [enemy]
	var sim := BattleSimulation.new(encounter,PriorityAI.new())
	if manual:
		t.check(sim.queue_skill(0,0,1).is_empty(),"queue " + rule.skill.title)
	sim.step()
	var action := sim.state.units[0].action
	t.check(action and action.skill == rule.skill,"activate " + rule.skill.title)
	if not action: return
	while sim.state.tick < action.due: sim.step()
	var target := sim.state.units[1]
	var id: StringName = rule.skill.relationships()[&"produces"][0]
	t.check(target.has_status(id) and target.health < target.max_health,rule.skill.title + " applies on hit")
	t.check(target.statuses[0].skill_id == rule.skill.id,"application attribution")


func _test_stacks(t, data: StatusDefinition) -> void:
	var sim: BattleSimulation = t.duel(IGNITE)
	var unit := sim.state.units[0]
	unit.definition.instance_id = &"hero"
	var first := unit.apply_status(data,1,1).instance
	sim.advance(1.0)
	var second := unit.apply_status(data,1,2).instance
	var saved := {}
	sim.state.save_statuses(saved)
	t.check(BattleState.valid_statuses(saved,Catalog,["hero"]),data.title + " valid save")
	unit.remove_status(data.id)
	sim.state.restore_statuses(saved,Catalog)
	t.check(unit.statuses.size() == 2 and unit.statuses[0].remaining == first.remaining and unit.statuses[1].remaining == second.remaining,"restore independent timers")
	sim.advance(data.duration-1)
	t.check(unit.statuses.size() == 1 and unit.statuses[0].remaining == BattleState.HZ,"first stack expires independently")
	unit.apply_status(data,1,3)
	EffectContext.new(0,unit,unit,IGNITE,sim.events).cleanse(1)
	t.check(unit.statuses.size() == 1 and unit.statuses[0].potency == 2,"cleanse newest " + data.title)
	sim.advance(1)
	t.check(not unit.has_status(data.id),"last stack expires")


func _test_mark(t) -> void:
	var skill := preload("res://content/skills/mark.tres").prepared({"Marksmanship":20})
	var sim: BattleSimulation = t.duel(skill)
	var target := sim.state.units[1]
	var ctx := EffectContext.new(0,sim.state.units[0],target,skill,sim.events)
	skill.effects[0].resolve(ctx)
	t.check(target.status_index.count(MARK.id) == 3 and MARK.modifier_summary(3) == "+30% hit damage taken","Marksmanship adds independent Marks")
	t.check(ctx.hit(20,0,&"").amount == 26,"additive Mark damage")
	ctx.cleanse(1)
	var before := target.health
	ctx.indirect_damage(20)
	t.check(before - target.health == 20,"Mark leaves indirect damage unchanged")
	ctx.cleanse(1)
	ctx.heal(10)
	t.check(target.health == before - 10,"Mark leaves healing unchanged")
	before = target.health
	ctx.poison(2,5)
	sim.advance(5)
	t.check(before - target.health == 10,"Mark leaves Poison unchanged")
	t.check(ctx.hit(20,0,&"").amount == 20,"Mark expires after five seconds")


func _test_scaling(t) -> void:
	var lacerate := LACERATE.duplicate(true) as SkillDefinition
	lacerate.tune({"Strength":10,"Tactics":5})
	t.check(lacerate.effects[0].hit.weapon_percent == 480 and lacerate.effects[0].on_hit[0].stack_count == 2,"Strength and Tactics scale independently")
	var ignite := IGNITE.duplicate(true) as SkillDefinition
	ignite.tune({"Fire Mastery":10})
	t.check(ignite.effects[0].hit.amount == 20 and ignite.effects[0].on_hit[0].stack_count == 2,"Fire Mastery scales hit and burn")
	for skill in [preload("res://content/skills/blinding_shot.tres"),preload("res://content/skills/frostbolt.tres")]:
		var tuned := skill.duplicate(true) as SkillDefinition
		tuned.tune({"Marksmanship":10} if skill.id == &"blinding_shot" else {"Channeling":10})
		t.check(tuned.effects[0].hit.amount == 20 and tuned.effects[0].on_hit[0].stack_count == 2,"hit and stacks scale for " + skill.title)


func _test_enemy_poison_cooldowns(t) -> void:
	for skill in [preload("res://content/skills/bite.tres"), preload("res://content/skills/venom_strike.tres")]:
		var sim: BattleSimulation = t.duel(skill)
		var enemy := sim.state.units[1]
		var slot := enemy.loadout.get_slot(0)
		t.check(sim.start(enemy,slot,sim.state.units[0]),skill.title + " available immediately")
		while enemy.action: sim.step()
		sim.advance(5)
		t.check(not sim.state.units[0].has_status(&"Poison") and slot.remaining == BattleState.ticks(3),skill.title + " still cooling down after Poison expires")
		sim.advance(3)
		t.check(slot.is_ready(),skill.title + " ready after eight seconds")


func _test_rates(t) -> void:
	for skill in [preload("res://content/skills/bite.tres"), preload("res://content/skills/venom_strike.tres"),
			preload("res://content/skills/venom_dart.tres"), LACERATE, IGNITE]:
		var sim: BattleSimulation = t.duel(skill)
		var target := sim.state.units[1]
		var ctx := EffectContext.new(0,sim.state.units[0],target,skill,sim.events)
		var effect := skill.effects[0].on_hit[0].duplicate(true) as DamageOverTimeEffect
		var seconds := 10 if skill == LACERATE else (3 if skill == IGNITE else 5)
		var total := 60 if skill == LACERATE else (42 if skill == IGNITE else 50)
		effect.resolve(ctx)
		t.check(target.statuses.size() == 1 and target.statuses[0].remaining == seconds * BattleState.HZ,skill.title + " inherits duration")
		sim.advance(seconds)
		t.check(target.health == target.max_health - total and target.statuses.is_empty(),skill.title + " damage per stack")
		effect.duration_override = 1
		effect.stack_count = 2
		effect.resolve(ctx)
		sim.advance(1)
		t.check(target.health == target.max_health - total - 2 * effect.strength() and target.statuses.is_empty(),skill.title + " two short stacks")


func _test_combined_ticks(t) -> void:
	var sim: BattleSimulation = t.duel(IGNITE)
	var target := sim.state.units[1]
	target.apply_status(MARK,0)
	target.apply_status(BLEED,0,6,2)
	target.apply_status(BURN,0,14,1)
	sim.advance(0.5)
	target.apply_status(BLEED,0,6,2)
	sim.advance(0.5)
	var ticks := sim.events.filter(func(e): return e.kind == BattleEvent.PERIODIC_DAMAGE)
	t.check(ticks.size() == 2 and ticks[0].status_id == BLEED.id and ticks[0].amount == 12 and ticks[1].status_id == BURN.id and ticks[1].amount == 14,"Mark leaves combined Bleed and Burn ticks unchanged")
	sim.advance(1.5)
	ticks = sim.events.filter(func(e): return e.kind == BattleEvent.PERIODIC_DAMAGE)
	t.check(ticks.size() == 3 and ticks[2].amount == 12 and not target.has_status(BLEED.id),"no extra tick on staggered expiry")

	sim = BattleSimulation.new(t.ENCOUNTER,t.Passive.new())
	target = sim.state.units[3]
	target.apply_status(BLEED,0,6,1)
	target.apply_status(BLEED,1,12,1)
	sim.advance(1)
	ticks = sim.events.filter(func(e): return e.kind == BattleEvent.PERIODIC_DAMAGE and e.status_id == BLEED.id)
	t.check(ticks.size() == 1 and ticks[0].amount == 18 and ticks[0].actor_id == 0,"shared tick across sources")
	if ticks.is_empty(): return
	var meter := preload("res://combat/simulation/battle_metrics.gd").new(3)
	meter.record(ticks[0])
	t.check(meter.team.damage == 18 and meter.heroes[0].damage == 6 and meter.heroes[1].damage == 12,"combined damage credited proportionally")


func _test_damage(t) -> void:
	var sim: BattleSimulation = t.duel(IGNITE)
	var target := sim.state.units[1]
	target.definition.armor = 1000
	target.apply_status(preload("res://content/statuses/guard.tres"),1,100)
	target.apply_status(BLEED,0,2)
	target.apply_status(BURN,0,7)
	var before := target.health
	sim.advance(10)
	var ticks := {BLEED.id:0,BURN.id:0}
	for event in sim.events:
		if event.kind == BattleEvent.PERIODIC_DAMAGE:
			ticks[event.status_id] += 1
			t.check(event.actor_id == 0 and event.amount == (2 if event.status_id == BLEED.id else 7),"periodic damage credit")
	t.check(ticks[BLEED.id] == 10 and ticks[BURN.id] == 3,"damage includes final ticks")
	t.check(before-target.health == 41 and target.has_status(&"Guard"),"damage bypasses armor and Guard")


func _test_speed(t) -> void:
	var sim: BattleSimulation = t.duel(IGNITE)
	var unit := sim.state.units[0]
	sim.queue_order(0,0,1)
	sim.step()
	var due := unit.action.due
	var stats := unit.stats
	var weapon := stats.activation_time(LACERATE)
	for i in range(1,6):
		unit.apply_status(BLIND,1)
		unit.apply_status(FREEZE,1)
		t.check(is_equal_approx(stats.get_value(Stat.HIT_CHANCE),pow(.75,i)),"compound accuracy")
		t.check(is_equal_approx(stats.activation_time(IGNITE),.5/pow(.8,i)),"compound cast time")
		t.check(is_equal_approx(stats.activation_time(LACERATE),weapon/pow(.8,i)),"compound weapon time")
	t.check(unit.action.due == due,"current action keeps its timing")
	unit.apply_status(preload("res://content/statuses/hunters_fury.tres"),0)
	t.check(is_equal_approx(stats.get_value(Stat.ATTACK_SPEED),1.33*pow(.8,5)),"Freeze multiplies buffed speed")


func _test_misses(t) -> void:
	var sim: BattleSimulation = t.duel(IGNITE)
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var context := EffectContext.new(0,actor,target,IGNITE,sim.events)
	var reference := RandomNumberGenerator.new()
	reference.state = actor.hit_rng.state
	var block_state := target.block_rng.state
	actor.apply_status(BLIND,1)
	target.apply_status(preload("res://content/statuses/mark.tres"),0)
	var misses := 0
	var saved_roll := actor.hit_rng.state
	for i in 40:
		target.health = target.max_health
		target.apply_status(preload("res://content/statuses/guard.tres"),1,1)
		target.remove_status(BURN.id)
		var missed := reference.randf() >= .75
		if missed: saved_roll = actor.hit_rng.state
		var index := sim.events.size()
		IGNITE.effects[0].resolve(context)
		t.check(sim.events[index].missed == missed and target.has_status(BURN.id) != missed,"seeded roll gates on-hit effects")
		t.check(target.has_status(&"Guard") == missed,"miss leaves Guard intact")
		if missed:
			misses += 1
			t.check(target.health == target.max_health and not context.last_hit.landed,"miss deals no damage")
	t.check(misses > 0 and misses < 40 and target.block_rng.state == block_state,"independent RNG streams")
	# Replay an observed miss against a defender who can also block.
	actor.hit_rng.state = saved_roll
	target.apply_status(preload("res://content/statuses/divine_protection.tres"),1)
	t.check(context.hit(10,10,&"Mark").missed and target.has_status(&"Mark"),"miss preserves Mark")
	t.check(target.block_rng.state == block_state,"miss skips defender block roll")


func _test_fractional_expiry(t) -> void:
	for seconds in [0.25,1.0,1.5,3.95,4.0]:
		var duel: BattleSimulation = t.duel(IGNITE)
		var victim := duel.state.units[1]
		victim.apply_status(BURN,0,8,seconds)
		duel.advance(seconds)
		var ticks := duel.events.filter(func(e): return e.kind == BattleEvent.PERIODIC_DAMAGE)
		t.check(victim.max_health - victim.health == roundi(8 * seconds) and ticks.size() == ceili(seconds),"natural Burn expiration at %s seconds" % seconds)
	var sim: BattleSimulation = t.duel(IGNITE)
	var target := sim.state.units[1]
	target.apply_status(BURN,0,8,1.75)
	sim.advance(1.5)
	target.remove_status(BURN.id,StatusInstance.EndReason.CLEANSED)
	sim.advance(0.5)
	t.check(target.max_health - target.health == 8,"early cleanse discards unpaid fraction")
	target.apply_status(BURN,0,1,0.5)
	target.apply_status(BURN,0,1,0.5)
	sim.advance(0.5)
	t.check(target.max_health - target.health == 9,"combine fractional stacks before rounding")
	target.apply_status(BURN,0,8,0.05)
	sim.advance(0.05)
	t.check(sim.events.filter(func(e): return e.kind == BattleEvent.PERIODIC_DAMAGE).size() == 2,"no zero damage expiry event")
	var extended := target.apply_status(BURN,0,8,1.25).instance
	sim.advance(1)
	var context := EffectContext.new(0,sim.state.units[0],target,IGNITE,sim.events)
	context.retime(extended,extended.remaining + BattleState.ticks(0.5))
	sim.advance(0.25)
	t.check(target.max_health - target.health == 17,"extension postpones final payment")
	sim.advance(0.5)
	t.check(target.max_health - target.health == 23,"extended fraction uses the new expiration")
	for legacy in [false,true]:
		sim = t.duel(IGNITE)
		target = sim.state.units[1]
		target.apply_status(BURN,0,8,2)
		sim.advance(0.75)
		var late := target.apply_status(BURN,0,8,1.5).instance
		sim.advance(0.5)
		t.check(BURN.behaviors[0].pending_damage(late) == 4,"late join has only a half tick outstanding")
		var saved := late.snapshot("hero")
		if legacy: saved.erase("paid_through")
		var copy := StatusInstance.from_snapshot(saved,BURN,0)
		t.check(copy.paid_through == late.paid_through,"restore late stack payment phase")
		target.restore_statuses([copy])
		sim.advance(0.75)
		t.check(target.max_health - target.health == 16,"late stack waits for expiry instead of receiving an extra full tick")
		sim.advance(0.25)
		t.check(target.max_health - target.health == 20,"restored late stack pays its remaining fraction once")
