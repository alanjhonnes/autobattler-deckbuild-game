extends RefCounted

class Observer extends CombatReaction:
	var sim: BattleSimulation
	var summary: ActionResult
	var restarted := false
	var attempted := false
	var anchor := -1
	func react(hook: Hook, context: EffectContext, result: Variant) -> void:
		if hook != Hook.ACTION_RESOLVED or attempted: return
		attempted = true
		summary = result.result
		anchor = context.target_id()
		restarted = sim.start(sim.state.units[0],result.slot,sim.state.units[1])

func run(t) -> bool:
	for grouped in [false,true]:
		var skill := SkillDefinition.new()
		skill.timing = SkillDefinition.Timing.INSTANT
		skill.cooldown = 2
		skill.energy_cost = 5
		skill.effects = [DamageEffect.new()]
		if grouped: skill.targeting.pattern = TargetSelector.Pattern.ALL
		else: skill.effects.append(skill.effects[0])
		var sim: BattleSimulation = t.duel(skill)
		var actor := sim.state.units[0]
		if grouped: sim.state.units.append(CombatantState.new(actor.definition,2,true))
		var observer := Observer.new()
		observer.sim = sim
		actor.reactions.append(observer)
		t.check(sim.start(actor,actor.loadout.slots[0],sim.state.units[1]),"accept test skill")
		t.check(observer.summary.damage == 20 and observer.anchor == 1,"two hits, stable completion context")
		t.check(observer.summary.recipients.size() == (2 if grouped else 1),"per-recipient results")
		t.check(not observer.restarted and actor.energy == 45,"no cooldown bypass")
		observer.sim = null
	_empowerments(t)
	_limits(t)
	_modifiers(t)
	_cancellation(t)
	_multi_hit_grants(t)
	_checkpoints(t)
	return true

const Sandbox = preload("res://app/dev/sandbox_setup.gd")
const Catalog = preload("res://content/catalog.tres")
const Stat = EmpowermentModifier.Stat
const Op = EmpowermentModifier.Modifier.Operation

func _demo(t, index: int) -> BattleSimulation:
	var setup := Sandbox.new()
	t.check(setup.restore(setup.demonstration(index)),"playable demonstration")
	t.check(setup.restore(JSON.parse_string(JSON.stringify(setup.serialize()))),"demonstration preset round trip")
	var sim := BattleSimulation.new(setup.snapshot(),t.Passive.new())
	setup.apply(sim.state)
	return sim

func _empowerments(t) -> void:
	for skill: SkillDefinition in Sandbox.EXAMPLES:
		t.check(skill not in Catalog.skills and skill.validate().is_empty(),"valid sandbox-only skill " + skill.title)
	var sim := _demo(t,0)
	var actor := sim.state.units[0]
	var foe := sim.state.units[1]
	var slots := actor.loadout.slots
	t.check(sim.start(actor,slots[0],actor),"focus granted")
	var grant := actor.statuses[0] as EmpowermentState
	t.check(grant and grant.uses == 1 and grant.remaining == 600,"timed grant")
	t.check(sim.events.back().kind == BattleEvent.GRANT,"grant event")
	t.check(ActionRules.preview(actor,slots.back()).modifiers.matches.is_empty(),"basic attack excluded")
	var preview := ActionRules.check(actor,slots[1],foe)
	var tip := preload("res://app/tooltip_content.gd").describe(slots[1].definition,actor.definition,null,false,"",actor.stats,preview)
	t.check(preview.energy == 10 and tip.cost.contains("10 energy") and tip.body.contains("30 damage"),"effective costs and output")
	actor.energy = 9
	t.check(not sim.start(actor,slots[1],foe) and grant.uses == 1,"rejected activation preserves uses")
	actor.energy = 10
	t.check(sim.queue_order(0,1,1) == "" and grant.uses == 1 and actor.energy == 10,"queue is pure")
	actor.pending = null
	t.check(sim.start(actor,slots[1],foe) and actor.energy == 0 and actor.statuses.is_empty(),"commit uses actual cost")
	var cast := actor.action
	t.check(cast.energy_paid == 10 and cast.modifiers.matches.size() == 1,"committed cost and detached match")
	sim.advance(1.25)
	t.check(cast.result.damage == 90 and cast.result.recipients.size() == 3,"one empowerment across all recipients")
	for id in [1,2,3]:
		t.check(cast.result.recipient(id).damage == 30,"30 damage per unarmored enemy")
	t.check(sim.events.filter(func(e): return e.kind == BattleEvent.CONSUME).size() == 1,"one use for two bonuses")
	t.check(ActionRules.preview(actor,slots[1]).energy == 12,"normal price after consumption")
	sim.advance(0.35)
	slots[1].remaining = 0
	actor.energy = 80
	actor.apply_status(grant.definition,0)
	t.check(sim.start(actor,slots[1],foe) and EffectContext.new(sim.state.tick,foe,actor,null,sim.events).interrupt(),"interrupted empowered action")
	t.check(actor.energy == 70 and actor.statuses.is_empty(),"interruption keeps cost and use")
	slots[1].remaining = 0
	var first := actor.apply_status(grant.definition,0).instance
	var stale := ActiveAction.new(slots[1],1,sim.state.tick,1.0)
	stale.modifiers = ActionRules.preview(actor,slots[1]).modifiers
	var version := first.version
	var invalid := grant.definition.duplicate() as EmpowermentDefinition
	invalid.uses = 0
	t.check(not actor.apply_status(invalid,0).applied and first.version == version,"invalid refresh preserves live state")
	var refresh := actor.apply_status(grant.definition,0)
	EmpowermentRuntime.consume(actor,stale,EffectContext.new(0,actor,actor,null,sim.events))
	t.check(refresh.refreshed and first.version != version and actor.statuses.size() == 1 and first.uses == 1,"stale match cannot consume refreshed grant")
	first.remaining = 1
	actor.energy = 10
	t.check(sim.queue_order(0,1,1).is_empty(),"queue while empowered")
	sim.step()
	t.check(sim.events.back().kind == BattleEvent.DROPPED and actor.energy >= 10 and actor.statuses.is_empty(),"expired discount rechecked before start")
	t.check(sim.events[-2].kind == BattleEvent.GRANT_EXPIRED,"expiration is not consumption")

func _limits(t) -> void:
	var sim := _demo(t,1)
	var actor := sim.state.units[0]
	var foe := sim.state.units[1]
	var slots := actor.loadout.slots
	t.check(sim.start(actor,slots[0],actor) and sim.start(actor,slots[1],actor),"three-use and timed recovery grants")
	var grant := actor.statuses[0] as EmpowermentState
	var recovery := actor.statuses[1]
	var rule := recovery.triggers[0]
	var ctx := EffectContext.new(0,actor,foe,null,sim.events)
	var health := actor.health
	ctx.hit(0,0,&"")
	t.check(rule.activations == 0,"zero damage fails the filter before spending")
	ctx.hit(1,0,&"")
	ctx.hit(1,0,&"")
	t.check(actor.health == health+4 and rule.remaining == 120 and rule.activations == 1,"same tick trigger cooldown")
	sim.advance(0)
	t.check(rule.remaining == 120,"pause freezes trigger cooldown")
	sim.advance(119.0/60)
	ctx.hit(1,0,&"")
	t.check(rule.remaining == 1 and rule.activations == 1,"early trigger rejected")
	sim.step()
	actor.health = actor.max_health
	ctx.hit(1,0,&"")
	t.check(rule.activations == 2 and rule.remaining == 120,"exact boundary and capped heal count")
	sim.advance(2)
	ctx.hit(1,0,&"")
	t.check(not rule.ready() and rule.activations == 2 and recovery in actor.statuses,"exhaustion does not remove the status")
	actor.apply_status(recovery.definition,0)
	t.check(recovery.triggers[0].ready() and recovery.triggers[0].activations == 0,"refresh resets limits")
	ctx.hit(1,0,&"")
	sim.advance(0.5)
	t.check(sim.start(actor,slots.back(),foe) and grant.uses == 2,"basic attack consumes a charge")
	var catalog := Catalog.duplicate() as ContentCatalog
	catalog.statuses.append(grant.definition)
	catalog.statuses.append(recovery.definition)
	var saved := {}
	sim.state.save_statuses(saved)
	saved = JSON.parse_string(JSON.stringify(saved))
	var hero := String(actor.definition.instance_id)
	t.check(BattleState.valid_statuses(saved,catalog,[hero]),"checkpoint validates trigger and grant states")
	var copy := _demo(t,1)
	copy.state.restore_statuses(saved,catalog)
	var restored := copy.state.units[0]
	t.check(restored.statuses[0].uses == 2 and restored.statuses[0].activation_id == 0,"carried charges detach action identity")
	var trigger := restored.statuses[1].triggers[0]
	t.check(trigger.remaining == 90 and trigger.activations == 1,"status trigger survives checkpoint")
	saved[hero][0].uses = -1
	t.check(not BattleState.valid_statuses(saved,catalog,[hero]),"reject corrupt charge count")
	for i in 4:
		if i: sim.start(actor,slots.back(),foe)
		var attack := actor.action
		sim.advance(2)
		t.check(attack.result.damage == roundi(actor.definition.attack * (1.25 if i < 3 else 1.0)),"three empowered attacks, then normal")
	t.check(grant not in actor.statuses,"final use removes grant")

func _bonus(stat: Stat, value: float, operation := Op.FLAT) -> EmpowermentModifier:
	var bonus := EmpowermentModifier.new()
	bonus.stat = stat
	bonus.operation = operation
	bonus.value = value
	return bonus

func _modifiers(t) -> void:
	var sim := _demo(t,0)
	var actor := sim.state.units[0]
	var foe := sim.state.units[1]
	var grant := EmpowermentDefinition.new()
	grant.id = &"test"
	grant.title = "Power"
	grant.required_tags = [GameplayTag.SPELL]
	grant.bonuses = [_bonus(Stat.DAMAGE,2),_bonus(Stat.OUTPUT,1.5,Op.MULTIPLY),_bonus(Stat.HEALING,0.2,Op.INCREASED),
		_bonus(Stat.POTENCY,2),_bonus(Stat.PENETRATION,0.5),_bonus(Stat.ADRENALINE,-1),_bonus(Stat.SPEED,0.5,Op.INCREASED)]
	actor.apply_status(grant,0)
	sim.start(actor,actor.loadout.slots[0],actor)
	var preview := ActionRules.preview(actor,actor.loadout.slots[1])
	var snapshot := preview.modifiers
	t.check(snapshot.matches.size()==2 and snapshot.magnitude(Stat.DAMAGE,10)==20,"distinct grants compose before rounding")
	t.check(snapshot.magnitude(Stat.HEALING,10)==18 and snapshot.magnitude(Stat.POTENCY,10)==17,"output and specific multipliers")
	t.check(snapshot.apply(Stat.ADRENALINE,0)==0 and snapshot.apply(Stat.ADRENALINE,2)==1,"cost floors")
	t.check(is_equal_approx(preview.duration,1.25/1.5),"speed preview")
	var cast := ActiveAction.new(actor.loadout.slots[1],1,0,1)
	cast.modifiers = snapshot
	foe.definition = foe.definition.duplicate()
	foe.stats = CombatantState.Stats.new(foe.definition,foe.statuses)
	foe.definition.armor = 100
	var ctx := EffectContext.new(0,actor,foe,null,[],cast)
	t.check(ctx.hit(10,0,&"").amount == 13,"50% penetration against 100 armor")
	grant.bonuses[0].value = 100
	t.check(snapshot.magnitude(Stat.DAMAGE,10)==20,"frozen activation snapshot")
	var fraction := EmpowermentDefinition.new()
	fraction.id = &"boundary"
	fraction.title = "Rounding"
	fraction.bonuses = [_bonus(Stat.DAMAGE,0.7,Op.INCREASED)]
	actor.clear_temporary()
	actor.apply_status(fraction,0)
	t.check(ActionRules.preview(actor,actor.loadout.slots[1]).modifiers.magnitude(Stat.DAMAGE,5) == 9,"round 8.5 up after applying bonuses")

func _multi_hit_grants(t) -> void:
	var skill := SkillDefinition.new()
	var strike := DamageEffect.new()
	strike.weapon_percent = 130
	skill.type_flags = SkillTypeRegistry.bit(&"attack")
	skill.effects = [strike,strike]
	var sim: BattleSimulation = t.duel(skill)
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var prepared: SkillDefinition = Sandbox.EXAMPLES[1].private_copy()
	var grant := prepared.effects[0].status as EmpowermentDefinition
	grant.bonuses[0].value = 0.30
	t.check(Sandbox.EXAMPLES[1].effects[0].status.bonuses[0].value == 0.25,"preparing a grant isolates external modifier data")
	var blocked := grant.duplicate() as EmpowermentDefinition
	blocked.id = &"filtered"
	blocked.excluded_tags = [GameplayTag.ATTACK]
	var excluded := actor.apply_status(blocked,0).instance as EmpowermentState
	var active := actor.apply_status(grant,0).instance as EmpowermentState
	var slot := actor.loadout.slots[0]
	var q := ActionRules.check(actor,slot,target)
	t.check(q.modifiers.matches.size() == 1 and q.modifiers.matches.has(grant.id),"excluded tags veto matching scopes")
	t.check(sim.start(actor,slot,target) and active.uses == 2 and excluded.uses == 3,"multi-hit attack spends only one matching use")
	var accepted := actor.action
	# The coefficient and bonus apply before rounding, including when the
	# effective weapon damage changes while the attack is in flight.
	var buff := StatusDefinition.flag(&"extra_damage")
	buff.modifiers[CombatStat.Type.ATTACK] = 1.0
	actor.apply_status(buff,0)
	var expected := roundi(actor.stats.attack_value() * 1.30 * 1.30)
	t.check(strike.preview_text(actor.stats.attack_value(),accepted.modifiers) == "%d damage" % expected,"preview retains fractional weapon damage")
	sim.advance(3)
	t.check(accepted.result.damage == expected * 2 and accepted.result.recipient(1).hits.size() == 2,"both hits keep the grant and impact-time attack value")
	t.check(sim.events.filter(func(e): return e.kind == BattleEvent.CONSUME).size() == 1,"one consumption event per grant and activation")

func _cancellation(t) -> void:
	var sim := _demo(t,0)
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var slots := actor.loadout.slots
	sim.start(actor,slots[0],actor)
	var before := actor.energy
	for i in 6: ActionRules.check(actor,slots[1],target)
	t.check(actor.statuses[0].uses == 1 and actor.energy == before,"repeated previews never commit")
	sim.start(actor,slots[1],target)
	var cast := actor.action
	for id in cast.target_ids: sim.state.units[id].health = 0
	actor.definition = actor.definition.duplicate()
	actor.definition.regeneration = 0
	actor.stats = CombatantState.Stats.new(actor.definition,actor.statuses)
	sim.advance(1.25)
	t.check(cast.result.phase == ActionResult.Phase.CANCELLED and cast.result.damage == 0,"no living recipients cancels action")
	t.check(actor.energy == before-10 and actor.statuses.is_empty(),"cancellation keeps payment and charge")
	t.check(sim.events[0].activation_id != cast.activation_id and sim.events.back().activation_id == cast.activation_id,"deterministic activation identity")

const Setup = preload("res://party/party_setup.gd")
const Adventure = preload("res://party/adventure.gd")
const Party = preload("res://expedition/party.gd")
const Campaign = preload("res://story/campaign.gd")

func _seed_statuses(state: BattleState) -> void:
	var actor := state.units[0]
	var strikes := actor.apply_status(Sandbox.EXAMPLES[1].effects[0].status,0).instance as EmpowermentState
	strikes.uses -= 1
	strikes.activation_id = 3
	strikes.binding_id = actor.loadout.slots[0].binding_id
	strikes.bonuses[0].value = 0.4
	var recovery := actor.apply_status(Sandbox.EXAMPLES[2].effects[0].status,0).instance
	recovery.triggers[0].commit()
	recovery.triggers[0].remaining -= 9
	recovery.remaining -= 9
	recovery.elapsed = 9
	state.outcome = "Victory"

func _check_carried(t, state: BattleState, mode: String) -> void:
	var actor := state.units[0]
	t.check(actor.statuses.size() == 2,mode + " carries both statuses")
	if actor.statuses.size() != 2: return
	var strikes := actor.statuses[0] as EmpowermentState
	t.check(strikes.uses == 2 and strikes.bonuses[0].value == 0.4,mode + " partial grant and detached modifier")
	t.check(strikes.activation_id == 0 and strikes.source_id == 0 and strikes.binding_id == actor.loadout.slots[0].binding_id,mode + " source survives without local activation")
	var recovery := actor.statuses[1]
	var reaction := recovery.triggers[0]
	t.check(reaction.activations == 1 and reaction.remaining == 111 and recovery.remaining == 1191,mode + " pauses both clocks")

func _checkpoints(t) -> void:
	# Simulate registered production status IDs for the mode loaders. No skill,
	# passive, discovery or reward entries are installed.
	var registry: ContentCatalog = Catalog
	var original := registry.statuses
	registry.statuses = original.duplicate()
	for i in [1,2]: registry.statuses.append(Sandbox.EXAMPLES[i].effects[0].status)
	var setup := Setup.new(t.ENCOUNTER)
	var run := Adventure.new(setup)
	var state := BattleState.new(run.current())
	_seed_statuses(state)
	run.resolve(0,state)
	var restored := Adventure.new(setup)
	t.check(restored.restore(JSON.parse_string(JSON.stringify(run.serialize()))),"Adventure loads grants")
	state = BattleState.new(restored.current())
	restored.apply_resources(state)
	_check_carried(t,state,"Adventure")

	var party := Party.new()
	party.recruit("Warrior")
	var fight := EncounterDefinition.new()
	party.deploy(fight)
	state = BattleState.new(fight)
	_seed_statuses(state)
	party.victory(state,0)
	var loaded := Party.new()
	t.check(loaded.restore(JSON.parse_string(JSON.stringify(party.serialize()))),"Expedition loads grants")
	fight = EncounterDefinition.new()
	loaded.deploy(fight)
	state = BattleState.new(fight)
	loaded.apply(state)
	_check_carried(t,state,"Expedition")

	var game := Campaign.new()
	game.start("Warrior")
	game.quest()
	game.deploy("road",["Hero"])
	state = BattleState.new(game.encounter())
	_seed_statuses(state)
	game.resolve(game.data.attempt,state)
	game.data = JSON.parse_string(JSON.stringify(game.data))
	t.check(game.valid(game.data),"Story loads grants")
	state = BattleState.new(game.encounter())
	game.prepare(state)
	_check_carried(t,state,"Story")
	registry.statuses = original
