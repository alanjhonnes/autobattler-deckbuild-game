extends RefCounted

const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Equipped = preload("res://combat/ai/equipped_skill_condition.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const Tooltip = preload("res://app/tooltip_content.gd")
const Basic = preload("res://content/skills/basic_attack.tres")
const Fireball = preload("res://content/skills/fireball.tres")
const Source = TriggeredReaction.AilmentSource
const Stat = EmpowermentModifier.Stat

func run(t) -> bool:
	_conditions(t)
	_reactions(t)
	_sources(t)
	_lethal_reaction(t)
	_stances(t)
	_refund(t)
	_stun(t)
	_ai(t)
	return true

func _fight(t, skills: Array[SkillDefinition], enemies := 1) -> BattleSimulation:
	var actor := CombatantDefinition.new()
	actor.regeneration = 0
	actor.instance_id = &"tester"
	actor.basic_attack = Basic
	for skill in skills:
		t.check(skill.validate().is_empty(),"valid skill " + skill.title)
		var rule := SkillRule.new()
		rule.skill = skill
		actor.priorities.append(rule)
	var encounter := EncounterDefinition.new()
	encounter.party = [actor]
	for i in enemies:
		var foe := CombatantDefinition.new()
		foe.basic_attack = Basic
		encounter.enemies.append(foe)
	return BattleSimulation.new(encounter,t.Passive.new())

func _use(sim: BattleSimulation, slot: int, target := 1) -> bool:
	var actor := sim.state.units[0]
	return sim.start(actor,actor.loadout.get_slot(slot),sim.state.units[target])

func _count(unit: CombatantState, data: StatusDefinition) -> int:
	return unit.statuses.filter(func(s): return s.definition.id == data.id).size()

func _events(sim: BattleSimulation, kind: StringName) -> Array:
	return sim.events.filter(func(e): return e.kind == kind)

func _conditions(t) -> void:
	var sim := _fight(t,[F.forked_cut(),F.winter(),F.flashover()])
	var foe := sim.state.units[1]
	t.check(_use(sim,0),"Forked Cut starts")
	sim.advance(1.6)
	t.check(_count(foe,F.Bleed) == 2,"new Bleed cannot enable its own bonus")
	_use(sim,0)
	sim.advance(1.6)
	t.check(_count(foe,F.Bleed) == 5,"previously bleeding enemy receives three")
	_use(sim,1)
	sim.advance(0.5)
	var first := foe.statuses[-2]
	var second := foe.statuses[-1]
	t.check(_count(foe,F.Freeze) == 2 and first.remaining == 180,"two independent three-second Freeze stacks")
	var newest := foe.apply_status(F.Poison,0).instance
	_use(sim,2)
	sim.advance(0.5)
	t.check(first in foe.statuses and newest in foe.statuses and second.end_reason == StatusInstance.EndReason.CONSUMED,"consume newest Freeze only")
	t.check(_count(foe,F.Burn) == 3 and _events(sim,BattleEvent.STACKS_CONSUMED).size() == 1,"conditional burn and consumption log")
	var ctx := EffectContext.new(0,sim.state.units[0],foe,null,sim.events)
	t.check(not ctx.consume_stacks(F.Freeze,2) and first in foe.statuses,"insufficient stacks have no partial cost")
	foe.remove_status(F.Freeze.id)
	_use(sim,2)
	sim.advance(0.5)
	t.check(_count(foe,F.Burn) == 5,"normal Flashover")
	var text := Tooltip.summary(F.winter(),null)
	t.check(text.contains("2 × Freeze") and text.contains("3s"),"tooltip includes stack count and override")
	var gate := F.prior(F.Freeze,DamageEffect.new(),2)
	t.check(not gate.validate().is_empty(),"reject spending more than the threshold")
	gate.minimum = 2
	foe.apply_status(F.Freeze,0)
	var hit := ctx.hit(1,0,&"")
	var hp := foe.health
	gate.resolve(ctx.linked(hit))
	t.check(foe.health == hp and _count(foe,F.Freeze) == 1,"threshold skips a single stack")
	foe.apply_status(F.Freeze,0)
	gate.resolve(ctx.linked(ctx.hit(1,0,&"")))
	t.check(foe.health == hp - 11 and not foe.has_status(F.Freeze.id),"spend two stacks to resolve branch")
	gate.consume = 0
	gate.check = F.Branch.Check.PRIOR_ABSENT
	gate.resolve(ctx.linked(ctx.hit(1,0,&"")))
	t.check(foe.health == hp - 22,"prior absence condition")

func _reactions(t) -> void:
	var sim := _fight(t,[F.adder(),F.twin_fangs(),F.salt(Source.HOSTILE)])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	foe.definition.armor = 100
	foe.definition.attack_speed = 0.25
	t.check(_use(sim,2),"apply curse")
	sim.advance(1)
	var curse := foe.statuses[0]
	t.check(_use(sim,0,0) and sim.start(foe,foe.loadout.slots[0],hero),"stance and enemy wind-up")
	var stance := hero.statuses[0]
	var block := StatusDefinition.flag(&"block")
	block.modifiers[CombatStat.Type.BLOCK_CHANCE] = 1.0
	foe.apply_status(block,1)
	_use(sim,1)
	sim.advance(1.6)
	t.check(_count(foe,F.Poison) == 0 and stance.triggers[0].activations == 0,"blocked attack spends no use")
	foe.remove_status(block.id)
	foe.apply_status(preload("res://content/statuses/guard.tres"),1,20)
	_use(sim,1)
	sim.advance(1.6)
	var applications := _events(sim,BattleEvent.APPLY_STACK)
	t.check(foe.action != null and _count(foe,F.Poison) == 3,"clean opener never interrupts")
	t.check(applications.size() == 3 and applications[0].origin == BattleEvent.Origin.SKILL and applications[2].origin == BattleEvent.Origin.STATUS,"stance applies last")
	t.check(foe.health == foe.max_health - 8 and curse.triggers[0].activations == 1,"one unmitigated curse payout despite three stacks")
	var metrics := Metrics.new(1)
	for event in sim.events: metrics.record(event)
	t.check(metrics.team.damage == 8 and _events(sim,BattleEvent.HIT).size() == 2,"indirect damage counted without another hit")
	foe.apply_status(curse.definition,0)
	t.check(curse.triggers[0].activations == 1,"refresh retains spent uses")
	_use(sim,1)
	sim.advance(1.6)
	t.check(not foe.action and _events(sim,BattleEvent.INTERRUPT).size() == 1,"prior Poison enables interrupt")
	t.check(_count(foe,F.Poison) == 6 and _events(sim,BattleEvent.INDIRECT_DAMAGE).size() == 2,"new action earns the second payout")
	t.check(stance.triggers[0].activations == 2,"stance spent once per landed action")

func _sources(t) -> void:
	for source in [Source.CASTER,Source.HOSTILE]:
		var sim := _fight(t,[F.winter()],2)
		var foe := sim.state.units[1]
		var curse: StatusDefinition = F.salt(source).effects[0].status
		# The two opponents attack the test hero. Only the first cast the curse.
		var hero := sim.state.units[0]
		var stack := hero.apply_status(curse,1).instance
		for id in [2,1]:
			var attacker := sim.state.units[id]
			var action := ActiveAction.new(attacker.loadout.slots[0],0,0,1)
			var ctx := EffectContext.new(0,attacker,hero,null,sim.events,action)
			ctx.apply_status(StatusDefinition.flag(&"mark"))
			ctx.apply_status(F.Burn)
			ctx.apply_status(F.Burn)
		var payouts := _events(sim,BattleEvent.INDIRECT_DAMAGE)
		t.check(payouts.size() == (1 if source == Source.CASTER else 2),"caster vs hostile application filter")
		t.check(payouts.all(func(e): return e.actor_id == 1 and e.target_id == 0),"curse credits its caster")
		hero.apply_status(curse,2)
		t.check(stack.source_id == 2 and stack.triggers[0].activations == payouts.size(),"new caster inherits remaining uses")
		var saved := {}
		sim.state.save_statuses(saved)
		var catalog := ContentCatalog.new()
		catalog.statuses = [curse,F.Burn,StatusDefinition.flag(&"mark")]
		t.check(BattleState.valid_statuses(saved,catalog,["tester"]),"curse checkpoint validates")
		sim.state.restore_statuses(saved,catalog)
		var restored := hero.statuses[0]
		var attempt := ActiveAction.new(foe.loadout.slots[0],0,0,1)
		EffectContext.new(0,foe,hero,null,sim.events,attempt).apply_status(F.Bleed)
		t.check(restored.source_id == -1 and restored.triggers[0].activations == payouts.size(),"missing caster never spends uses")
	var sweep := F.twin_fangs()
	sweep.targeting.pattern = TargetSelector.Pattern.ALL
	var sim := _fight(t,[F.adder(),sweep],3)
	_use(sim,0,0)
	for i in [1,2,3]: sim.state.units[i].apply_status(F.salt(Source.HOSTILE).effects[0].status,0)
	_use(sim,1)
	sim.advance(1.6)
	t.check(_events(sim,BattleEvent.INDIRECT_DAMAGE).size() == 3,"each cursed target triggers once")
	t.check(_events(sim,BattleEvent.APPLY_STACK).size() == 7,"one extra stance stack across all targets")
	_use(sim,2)
	sim.advance(1.6)
	t.check(_events(sim,BattleEvent.APPLY_STACK).size() == 8,"plain basic attack spends final stance use")

func _lethal_reaction(t) -> void:
	var sim := _fight(t,[F.winter()])
	var foe := sim.state.units[1]
	foe.health = 7
	foe.apply_status(F.salt(Source.HOSTILE).effects[0].status,0)
	_use(sim,0)
	sim.advance(0.5)
	var events := _events(sim,BattleEvent.INDIRECT_DAMAGE)
	t.check(events.size() == 1 and events[0].lethal and events[0].amount == 1,"curse caps damage at remaining health")
	t.check(sim.state.outcome == "Victory" and _events(sim,BattleEvent.DEFEAT).size() == 1,"reaction kill ends fight once")
	t.check(foe.statuses.is_empty() and _events(sim,BattleEvent.APPLY_STACK).size() == 1,"death stops remaining stack applications")

func _stances(t) -> void:
	var sim := _fight(t,[F.coiled(),F.adder(),F.hammer()])
	var hero := sim.state.units[0]
	t.check(_use(sim,0,0),"Coiled Spring starts")
	var old := hero.statuses[0]
	t.check(hero.has_status(&"Guard") and _use(sim,1,0),"entry Guard, then replacement")
	t.check(old.end_reason == StatusInstance.EndReason.REPLACED and not hero.has_status(&"spring"),"replacing Coiled Spring forfeits bonus")
	_use(sim,0,0)
	sim.advance(6)
	t.check(hero.has_status(&"spring") and _events(sim,BattleEvent.GRANT).size() == 1,"natural exit grants exactly once")
	t.check(ActionRules.preview(hero,hero.loadout.slots.back()).modifiers.matches.is_empty(),"excludes basics")
	t.check(_use(sim,2) and not hero.has_status(&"spring"),"spend at attack start")
	sim.advance(1.6)
	t.check(_events(sim,BattleEvent.HIT).back().amount == 32,"double attack damage")
	var on_swap := F.coiled()
	on_swap.effects[0].status.reactions[0].conditions.assign([TriggeredReaction.Condition.REPLACED])
	sim = _fight(t,[on_swap,F.adder()])
	_use(sim,0,0)
	_use(sim,1,0)
	t.check(_events(sim,BattleEvent.GRANT).size() == 1,"replacement can grant its own reward")
	_use(sim,0,0)
	sim.state.units[0].clear_temporary()
	t.check(_events(sim,BattleEvent.GRANT).size() == 1,"cleanup never pays")
	sim = _fight(t,[F.coiled()])
	_use(sim,0,0)
	hero = sim.state.units[0]
	EffectContext.new(0,sim.state.units[1],hero,null,sim.events).indirect_damage(hero.health)
	t.check(hero.statuses.is_empty() and _events(sim,BattleEvent.GRANT).is_empty(),"death never grants an exit reward")

func _refund(t) -> void:
	var sim := _fight(t,[F.bank(),Fireball],3)
	var hero := sim.state.units[0]
	t.check(_use(sim,0,0),"refund-only grant")
	var saved := {}
	sim.state.save_statuses(saved)
	var catalog := ContentCatalog.new()
	catalog.statuses = [hero.statuses[0].definition]
	t.check(BattleState.valid_statuses(saved,catalog,["tester"]),"refund grant persists")
	sim.state.restore_statuses(saved,catalog)
	var preview := ActionRules.preview(hero,hero.loadout.slots[1])
	var tip := Tooltip.describe(Fireball,hero.definition,null,false,"",hero.stats,preview)
	t.check(preview.energy == 12 and tip.cost.contains("6 returned"),"full cost and separate refund preview")
	hero.energy = 11
	t.check(not _use(sim,1) and hero.has_status(&"bank"),"must afford full price")
	hero.energy = 12
	t.check(_use(sim,1) and hero.energy == 0 and not hero.has_status(&"bank"),"commit and spend")
	sim.advance(1.25)
	t.check(hero.energy == 6 and _events(sim,BattleEvent.HIT).size() == 3,"one refund across three targets")
	var bonus := F.grant(&"invalid",Stat.ENERGY_REFUND,1.1)
	t.check(not bonus.validate().is_empty(),"refund above 100 percent is invalid")
	hero.apply_status(F.grant(&"a",Stat.ENERGY_REFUND,0.7),0)
	hero.apply_status(F.grant(&"b",Stat.ENERGY_REFUND,0.6),0)
	t.check(ActionRules.preview(hero,hero.loadout.slots[1]).modifiers.energy_refund(12) == 12,"combined refunds never exceed payment")
	saved.tester[0].bonuses[0][2] = 2.0
	t.check(not BattleState.valid_statuses(saved,catalog,["tester"]),"invalid refund rejected on restore")
	for discount in [1,12]:
		sim = _fight(t,[F.bank(),Fireball])
		hero = sim.state.units[0]
		_use(sim,0,0)
		hero.apply_status(F.grant(&"cheaper",Stat.ENERGY,-discount),0)
		_use(sim,1)
		sim.advance(1.25)
		t.check(hero.energy == (42 if discount == 1 else 48),"refund floors after discounts and free casts")
	sim = _fight(t,[F.bank(),Fireball])
	_use(sim,0,0)
	_use(sim,1)
	sim.state.units[0].energy = 49
	sim.advance(1.25)
	t.check(sim.state.units[0].energy == 50,"refund capped at max energy")
	sim = _fight(t,[F.bank(),Fireball])
	_use(sim,0,0)
	_use(sim,1)
	sim.state.units[1].health = 0
	sim.advance(1.25)
	t.check(sim.state.units[0].energy == 36 and _events(sim,BattleEvent.CANCEL).size() == 1,"canceled action never refunds")

func _stun(t) -> void:
	var sim := _fight(t,[F.bank(),Fireball])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	_use(sim,0,0)
	_use(sim,1)
	var cast := hero.action
	t.check(sim.queue_order(0,2,1).is_empty(),"queue a basic while casting")
	var stun: StatusDefinition = F.hammer().effects[0].on_hit[0].effects[0].status
	var ctx := EffectContext.new(0,foe,hero,null,sim.events)
	var interrupt_rule := preload("res://content/passives/opening_shot.tres").reactions[0]
	foe.passive_states.append(ReactionState.new(interrupt_rule))
	ctx.apply_status(stun)
	t.check(hero.has_status(&"Mark"),"successful stun interrupt fires interrupt passive")
	t.check(cast.result.phase == ActionResult.Phase.INTERRUPTED and not hero.action,"stun interrupts wind-up")
	t.check(hero.energy == 36 and not hero.has_status(&"bank") and not hero.loadout.slots[1].is_ready(),"interruption keeps payment, grant use and cooldown")
	t.check(not _use(sim,0,0) and sim.queue_order(0,0,0) == "Stunned","stun prevents instant skills and new orders")
	t.check(PriorityAI.new().choose(hero,sim.state) == null,"AI cannot start during stun")
	sim.advance(59.0 / 60)
	t.check(hero.pending and not hero.action,"existing order waits")
	sim.step()
	t.check(not hero.pending and hero.action and hero.action.slot.binding_id == &"basic","order resumes on expiry")
	for offset in [-1,0]:
		sim = _fight(t,[Fireball])
		hero = sim.state.units[0]
		_use(sim,0)
		cast = hero.action
		ctx = EffectContext.new(cast.due + offset,sim.state.units[1],hero,null,sim.events)
		ctx.apply_status(stun)
		t.check((hero.action != null) == (offset == 0),"same-tick action can finish")
		t.check(_events(sim,BattleEvent.INTERRUPT).size() == -offset,"only an actual interruption fires")
	sim = _fight(t,[F.hammer()])
	var empowered := TriggeredReaction.new()
	empowered.trigger = CombatReaction.Hook.ACTION_RESOLVED
	empowered.conditions = [TriggeredReaction.Condition.EMPOWERED]
	empowered.key = &"empowered"
	empowered.effects = [GuardEffect.new()]
	sim.state.units[0].passive_states.append(ReactionState.new(empowered))
	_use(sim,0)
	sim.advance(1.6)
	t.check(not sim.state.units[1].is_stunned(),"ordinary Oathhammer does not stun")
	for id in [&"a",&"b"]: sim.state.units[0].apply_status(F.grant(id,Stat.DAMAGE,1),0)
	_use(sim,0)
	sim.advance(1.6)
	var stuns := _events(sim,BattleEvent.STATUS).filter(func(e): return e.status_id == stun.id)
	t.check(sim.state.units[1].is_stunned() and stuns.size() == 1,"two grants cause only one stun")
	t.check(_events(sim,BattleEvent.INTERRUPT).is_empty(),"idle stun does not award interrupt")
	t.check(sim.state.units[0].passive_states[0].activations == 1,"one empowered completion across two grants")

func _ai(t) -> void:
	var sim := _fight(t,[F.winter(),F.bank()],2)
	var actor := sim.state.units[0]
	var first := sim.state.units[1]
	var second := sim.state.units[2]
	var equipped := Equipped.new()
	equipped.required_tags = [GameplayTag.ATTACK,GameplayTag.DAMAGE]
	t.check(not equipped.matches(actor,first,sim.state),"basic attack does not enable attack setup")
	equipped.required_tags = [GameplayTag.SPELL]
	t.check(equipped.matches(actor,first,sim.state),"equipped spell enables setup")
	var prefer := TargetRanking.new()
	prefer.kind = TargetRanking.Kind.MISSING_STATUS
	prefer.status = F.Freeze
	actor.definition.priorities[0].rankings = [prefer,TargetRanking.new()]
	first.apply_status(F.Freeze,0)
	sim.set_focus(1)
	var ai := PriorityAI.new()
	t.check(ai.choose(actor,sim.state).target == second,"prefer unfrozen target")
	second.apply_status(F.Freeze,0)
	t.check(ai.choose(actor,sim.state).target == first,"fallback to focus if all frozen")
