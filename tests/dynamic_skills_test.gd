extends RefCounted

const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Base = preload("res://tests/combat_mechanics_test.gd")
const Hook = CombatReaction.Hook
const Field = CombatValue.Field
const Op = AilmentOperationEffect.Operation
const Side = TriggeredReaction.Side
const Basic = preload("res://content/skills/basic_attack.tres")

func run(t) -> bool:
	_killing_branch(t)
	_query_actions(t)
	_targeted_branches(t)
	_atomic_conversion(t)
	_consumption_retaliation(t)
	_missing_expiry_actor(t)
	_nested_stances(t)
	_end_events(t)
	_trigger_roles(t)
	_checkpoint_guards(t)
	_lethal_transitions(t)
	_stack_safety(t)
	_all_anchor(t)
	_scaling_safety(t)
	_formula_parameters(t)
	_action_parameters(t)
	_effect_parameters(t)
	_queue_and_save(t)
	_requirements(t)
	_strikes(t)
	_repeat_limits(t)
	_events(t)
	_stacks(t)
	return true

func _value(field: Field, status: StatusDefinition = null) -> CombatValue:
	var value := CombatValue.new()
	value.field = field
	value.status = status
	return value

func _formula(value: CombatValue, multiplier: float) -> EffectFormula:
	var formula := EffectFormula.new()
	var term := FormulaTerm.new()
	term.value = value
	term.coefficient = multiplier
	formula.terms = [term]
	return formula

func _killing_branch(t) -> void:
	var damage := DamageEffect.new()
	damage.amount = 500
	var branch := TargetedEffect.new()
	branch.selection = TargetedEffect.Selection.ALL_ALLIES
	var heal := HealEffect.new()
	heal.amount = 10
	branch.effects = [heal]
	var skill := F.skill("Victory",damage,SkillDefinition.Timing.INSTANT)
	skill.targets_ally = false
	skill.targeting.pattern = TargetSelector.Pattern.SINGLE
	skill.effects.append(branch)
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	hero.health -= 20
	var initial := hero.health
	t.check(sim.start(hero,hero.loadout.slots[0],foe) and foe.health == 0 and hero.health == initial + 10,"a killing hit still allows party healing")
	var current := TargetedEffect.new()
	current.selection = TargetedEffect.Selection.CURRENT_ENEMY
	current.effects = [damage]
	t.check(current.recipients(hero,hero) == [sim.state.units[2]],"current enemy skips dead targets")

func _query_actions(t) -> void:
	var query := StatusQuery.new()
	query.category = StatusDefinition.Category.AILMENT
	query.source = StatusQuery.Source.CASTER
	var spend := ConsumeStatusEffect.new()
	spend.query = query
	spend.count = 2
	var reward := TargetedEffect.new()
	var heal := HealEffect.new()
	heal.amount = 0
	heal.amount_formula = _formula(_value(Field.CONSUMED_COUNT),7)
	reward.effects = [heal]
	var skill := F.skill("Drain stacks",spend,SkillDefinition.Timing.INSTANT)
	skill.targets_ally = false
	skill.targeting.pattern = TargetSelector.Pattern.SINGLE
	skill.effects.append(reward)
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var a := sim.state.units[1]
	var b := sim.state.units[2]
	var slot := hero.loadout.slots[0]
	var ai := PriorityAI.new()
	var rule := hero.definition.priorities[0]
	var rank := TargetRanking.new()
	rank.kind = TargetRanking.Kind.HIGHEST_QUERY
	rank.query = query
	rule.rankings = [rank]
	a.apply_status(F.Bleed,1)
	t.check(not ActionRules.allowed(hero,slot,a) and ai.choose(hero,sim.state).slot != slot,"foreign stacks cannot pay the cost")
	a.apply_status(F.Bleed,0)
	var first := b.apply_status(F.Bleed,0,0,4).instance
	var second := b.apply_status(F.Bleed,0,0,2).instance
	var third := b.apply_status(F.Bleed,0,0,3).instance
	t.check(query.read(hero,b,StatusQuery.Measure.DISTINCT_STATUSES) == 1 and query.read(hero,b) == 3,"query counts distinct statuses separately")
	t.check(query.read(hero,b,StatusQuery.Measure.SHORTEST) == 2 and query.read(hero,b,StatusQuery.Measure.LONGEST) == 4,"query durations in seconds")
	query.maximum_seconds = 2
	t.check(query.read(hero,b) == 1,"inclusive duration filter")
	query.maximum_seconds = -1
	var gate := CombatConditionAdapter.new()
	gate.condition = CombatCondition.new()
	gate.condition.value = _value(Field.QUERY)
	gate.condition.value.query = query
	gate.condition.threshold = 4
	rule.conditions = [gate]
	t.check(ai.choose(hero,sim.state).slot != slot and ActionRules.allowed(hero,slot,b),"AI-only query threshold leaves manual orders available")
	gate.condition.threshold = 1
	var choice := ai.choose(hero,sim.state)
	t.check(rule.describe().contains("highest") and choice.slot == slot and choice.target == b and query.read(hero,b) == 3,"rank eligible targets without spending")
	hero.health -= 30
	var before := hero.health
	t.check(sim.start(hero,slot,b),"commit targeted consumption")
	t.check(hero.health == before + 14 and query.read(hero,b) == 1,"consumed count reaches caster reward")
	t.check(first.end_reason == StatusInstance.EndReason.ACTIVE and second.end_notified and third.end_reason == StatusInstance.EndReason.CONSUMED,"newest first, consumed end events")
	spend.distinct = true
	spend.minimum = 2
	b.apply_status(F.Bleed,0)
	t.check(spend.rejection_for(hero,b) != "","distinct minimum blocks repeated status")
	spend.resolve(EffectContext.new(0,hero,b,skill,sim.events))
	t.check(query.read(hero,b) == 2,"failed minimum spends nothing")

func _targeted_branches(t) -> void:
	var branch := TargetedEffect.new()
	branch.selection = TargetedEffect.Selection.OTHER_ENEMY
	var cost := ConsumeStatusEffect.new()
	cost.query = StatusQuery.new()
	cost.query.status = F.Bleed
	branch.effects = [cost]
	var skill := F.skill("Secondary",branch)
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var a := sim.state.units[1]
	var b := sim.state.units[2]
	var ai := PriorityAI.new()
	var slot := hero.loadout.slots[0]
	t.check(ai.choose(hero,sim.state).slot != slot,"AI skips unavailable secondary target")
	b.apply_status(F.Bleed,0)
	var choice := ai.choose(hero,sim.state)
	t.check(choice.slot == slot and choice.target == a and not ActionRules.allowed(hero,slot,b),"secondary cost guides primary choice")
	var ctx := EffectContext.new(0,hero,a,skill,sim.events)
	branch.resolve(ctx)
	t.check(not b.has_status(F.Bleed.id) and ctx.target() == a,"secondary resolution preserves primary")
	branch.selection = TargetedEffect.Selection.ALL_ENEMIES
	branch.effects = [DamageEffect.new()]
	var hp := a.health
	branch.resolve(ctx)
	t.check(a.health < hp and a.health == b.health,"all living enemies receive one effect")
	branch.selection = TargetedEffect.Selection.LOWEST_ALLY
	branch.exclude_original = true
	t.check(branch.recipients(hero,hero).is_empty(),"lowest ally excludes primary")
	var status := preload("res://content/statuses/flurry.tres")
	var types := SkillTypeRegistry.bit(&"stance") | SkillTypeRegistry.bit(&"buff")
	var posture := hero.apply_status(status,0,0,5,false,null,ctx,types).instance
	cost.query.status = status
	cost.query.required_types = [&"stance"]
	cost.caster = true
	skill.effects = [cost]
	t.check(skill.validate().is_empty() and cost.query.read(hero,hero,StatusQuery.Measure.DISTINCT_TYPES) == 2,"multiple carried types on one status")
	cost.resolve(ctx)
	t.check(ctx.consumed_count == 1 and posture.end_notified and not hero.has_status(status.id),"caster consumption ends one stance")

func _requirements(t) -> void:
	var gate := CombatCondition.new()
	gate.value = _value(Field.STACKS,F.Bleed)
	gate.threshold = 3
	var damage := DamageEffect.new()
	damage.amount = 0
	damage.amount_formula = _formula(_value(Field.STACKS,F.Bleed),8)
	var skill := F.skill("Rupture",damage,SkillDefinition.Timing.CAST)
	skill.activation_requirement = gate
	skill.energy_cost = 5
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	var enemy := sim.state.units[1]
	var slot := hero.loadout.slots[0]
	var ai := PriorityAI.new()
	for i in 2: enemy.apply_status(F.Bleed,0)
	t.check(not sim.start(hero,slot,enemy) and hero.energy == 50 and slot.is_ready(),"requirement blocks before payment")
	t.check(ai.choose(hero,sim.state).slot != slot,"AI respects requirements")
	for i in 2: enemy.apply_status(F.Bleed,0)
	t.check(sim.queue_order(0,0,1).is_empty(),"valid at queue time")
	var ctx := EffectContext.new(0,hero,enemy,skill,sim.events)
	ctx.consume_stacks(F.Bleed,2)
	sim.step()
	t.check(not hero.action and hero.energy == 50,"recheck on start")
	for i in 2: enemy.apply_status(F.Bleed,0)
	t.check(sim.start(hero,slot,enemy),"commit with four stacks")
	ctx.consume_stacks(F.Bleed,2)
	sim.advance(1)
	t.check(enemy.health == 134 and hero.energy == 45,"two stacks remain at impact")
	skill.activation_requirement = null
	var adapter := CombatConditionAdapter.new()
	adapter.condition = gate
	hero.definition.priorities[0].conditions = [adapter]
	t.check(ai.choose(hero,sim.state).slot != slot and sim.start(hero,slot,enemy),"AI only condition permits manual use")
	var branch := ConditionalEffect.new()
	branch.check = ConditionalEffect.Check.CONDITION
	branch.condition = gate
	branch.effects = [damage]
	branch.resolve(ctx)
	t.check(enemy.health == 134,"branch skips without blocking base skill")
	var group := CombatCondition.new()
	group.test = CombatCondition.Test.NOT
	group.children = [gate]
	t.check(group.valid() and group.matches(hero,enemy),"negate reusable condition")
	group.test = CombatCondition.Test.ANY
	group.children.append(group)
	t.check(not group.valid(),"cycle rejected")
	group.children.clear()
	damage.amount_formula.maximum = 12
	t.check(damage.scaled(0,ctx) == 12,"formula clamp")
	gate.value = _value(Field.EVENT_AMOUNT)
	t.check(not gate.valid(),"event unavailable at start")

func _listen(unit: CombatantState, hook: Hook, side: TriggeredReaction.Side, payload: SkillEffect = null) -> ReactionState:
	var rule := TriggeredReaction.new()
	rule.key = StringName(str(hook))
	rule.trigger = hook
	rule.side = side
	if payload: rule.effects = [payload]
	else: rule.effects = [HealEffect.new()]
	var state := ReactionState.new(rule)
	unit.passive_states.append(state)
	return state

func _strikes(t) -> void:
	var multi := MultiHitEffect.new()
	multi.count = 3
	var strike := HitEffect.new()
	var hit := DamageEffect.new()
	hit.amount_formula = _formula(_value(Field.STACKS,F.Bleed),5)
	strike.hit = hit
	var rider := ConditionalEffect.new()
	rider.check = ConditionalEffect.Check.CONDITION
	rider.condition = CombatCondition.new()
	rider.condition.value = _value(Field.STACKS,F.Bleed)
	rider.effects = [F.stacks(F.Poison,1,0,4)]
	strike.on_hit = [F.stacks(F.Bleed,1,0,4),rider]
	multi.strike = strike
	var skill := F.skill("Serrated Flurry",multi)
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	t.check(sim.start(hero,hero.loadout.slots[0],foe),"start flurry")
	var action := hero.action
	sim.advance(1.6)
	var hits := action.result.recipient(1).hits
	t.check(hits.map(func(h): return h.amount) == [10,15,20],"recalculate every strike")
	t.check(hero.adrenaline == 1 and foe.health == 105,"one adrenaline and 45 damage")
	t.check(Base.new()._count(foe,F.Poison) == 2,"on-hit branch uses count before each strike")
	hit.amount_formula = null
	hit.amount = 15
	multi.strike = hit
	foe.definition.max_health = 100
	foe.health = 60
	var guard := GuardEffect.new()
	guard.reduction = 20
	var threshold := _listen(foe,Hook.HEALTH_CROSSING,Side.TARGET,guard)
	var losses := _listen(foe,Hook.DAMAGE_TAKEN,Side.TARGET,F.stacks(F.Poison,1,0,5))
	var ctx := EffectContext.new(0,hero,foe,skill,sim.events)
	multi.resolve(ctx)
	t.check(foe.health == 30 and threshold.activations == 1 and losses.activations == 2,"Guard resolves between strikes")
	ctx.heal(20)
	ctx.hit(1,0,&"")
	t.check(threshold.activations == 2,"healing to boundary rearms threshold")
	var block := StatusDefinition.flag(&"block")
	block.modifiers[CombatStat.Type.BLOCK_CHANCE] = 1
	foe.apply_status(block,1)
	var blocked := _listen(foe,Hook.BLOCK,Side.TARGET,guard)
	multi.resolve(ctx)
	t.check(blocked.activations == 3 and losses.activations == 3,"blocks distinct from HP loss")
	blocked.rule.once_per_action = true
	t.check(not blocked.rule.validate().is_empty(),"block cannot group")
	foe.clear_temporary()
	foe.health = 1
	var kills := _listen(hero,Hook.KILL,Side.ACTOR,guard)
	var before := sim.events.size()
	multi.resolve(ctx)
	t.check(kills.activations == 1 and sim.events.slice(before).filter(func(e): return e.kind == BattleEvent.HIT).size() == 1,"stop after lethal first hit")

func _repeat_limits(t) -> void:
	var repeat := MultiHitEffect.new()
	repeat.strike = DamageEffect.new()
	var cast := F.skill("Double blast",repeat,SkillDefinition.Timing.CAST)
	cast.type_flags = SkillTypeRegistry.bit(&"spell")
	cast.energy_cost = 12
	cast.targeting.pattern = TargetSelector.Pattern.ALL
	var sim := Base.new()._fight(t,[F.bank(),cast],2)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	sim.start(hero,hero.loadout.slots[0],hero)
	sim.start(hero,hero.loadout.slots[1],foe)
	var action := hero.action
	sim.advance(1)
	t.check(hero.energy == 42 and action.result.damage == 40,"one refund across two hits and two targets")
	t.check(action.result.recipient(1).hits.size() == 2 and action.result.recipient(2).hits.size() == 2,"independent result per target")
	var retaliate := IndirectDamageEffect.new()
	retaliate.amount = hero.health
	var reaction := _listen(foe,Hook.DAMAGE_TAKEN,Side.TARGET,retaliate)
	reaction.rule.recipient = TriggeredReaction.Role.ACTOR
	sim.start(hero,hero.loadout.slots[1],foe)
	action = hero.action
	sim.advance(1)
	t.check(hero.health == 0 and action.result.damage == 10 and sim.state.outcome == "Defeat","lethal retaliation stops remaining strikes and targets")
	var invalid := MultiHitEffect.new()
	invalid.strike = repeat
	t.check(not invalid.validate().is_empty(),"nested repetition rejected")

func _events(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ticks := _listen(hero,Hook.AILMENT_TICK,Side.ACTOR,GuardEffect.new())
	var kills := _listen(hero,Hook.KILL,Side.ACTOR,GuardEffect.new())
	var loss := _listen(foe,Hook.DAMAGE_TAKEN,Side.TARGET,GuardEffect.new())
	foe.apply_status(F.Poison,0,3,4)
	foe.apply_status(F.Poison,0,3,4)
	sim.advance(1)
	t.check(ticks.activations == 1 and loss.activations == 1 and foe.health == 144,"one combined periodic event")
	foe.health = 2
	sim.advance(1)
	t.check(kills.activations == 1 and sim.state.outcome == "Victory","periodic kill credit")
	sim = t.duel(Basic)
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	var heal := HealEffect.new()
	heal.amount = 0
	heal.amount_formula = _formula(_value(Field.EVENT_AMOUNT),0.5)
	_listen(foe,Hook.DAMAGE_TAKEN,Side.TARGET,heal)
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	ctx.indirect_damage(12)
	t.check(foe.health == 144,"reaction formula uses actual loss")
	kills = _listen(hero,Hook.KILL,Side.ACTOR,GuardEffect.new())
	ctx.indirect_damage(200)
	t.check(kills.activations == 1 and foe.health == 0,"indirect kill once")

func _stacks(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var enemy := sim.state.units[1]
	hero.definition.instance_id = &"tester"
	var ctx := EffectContext.new(0,enemy,hero,null,sim.events)
	var original := hero.apply_status(F.Poison,0,3,5).instance
	sim.advance(3)
	var op := AilmentOperationEffect.new()
	op.ailment = F.Poison
	op.seconds = 4
	op.resolve(ctx)
	t.check(original.remaining == 360 and original.duration_ticks == 300,"extension retains original duration")
	var saved := {}
	sim.state.save_statuses(saved)
	var catalog := ContentCatalog.new()
	catalog.statuses = [F.Poison]
	t.check(BattleState.valid_statuses(saved,catalog,["tester"]),"extended save valid")
	sim.state.restore_statuses(saved,catalog)
	original = hero.statuses[0]
	t.check(original.remaining == 360,"extended save restored")
	op.operation = Op.REFRESH
	op.resolve(ctx)
	t.check(original.remaining == 300,"refresh restores original duration")
	sim.advance(0.5)
	op.operation = Op.DUPLICATE
	var applied := _listen(enemy,Hook.STATUS_APPLIED,Side.ACTOR,GuardEffect.new())
	applied.rule.ailment_source = TriggeredReaction.AilmentSource.HOSTILE
	op.resolve(ctx)
	var copy := hero.statuses[1]
	t.check(hero.statuses.size() == 2 and copy.source_id == 1 and original.source_id == 0,"duplicate ownership")
	t.check(copy.remaining == original.remaining and copy.elapsed == original.elapsed and applied.activations == 1,"copy phase and application")
	var hp := hero.health
	sim.advance(0.5)
	t.check(hero.health == hp - 6,"both tick together")
	op.operation = Op.CONVERT
	op.count = 1
	op.destination = F.stacks(F.Burn,1,7,2)
	op.resolve(ctx)
	var burn := hero.statuses.back() as StatusInstance
	t.check(original in hero.statuses and burn.definition == F.Burn and burn.remaining == 120 and burn.potency == 7 and burn.source_id == 1 and applied.activations == 2,"convert newest stack")
	sim.advance(0.5)
	op.destination = null
	op.ailment = F.Burn
	op.operation = Op.DETONATE
	hp = hero.health
	op.resolve(ctx)
	t.check(hero.health == hp - 14 and not hero.has_status(F.Burn.id),"detonate only scheduled ticks")
	sim.advance(2)
	t.check(hero.health == hp - 20,"only original Poison remains")
	op.operation = Op.DUPLICATE
	op.count = 0
	op.ailment = F.Poison
	op.stack_cap = 3
	op.resolve(ctx)
	op.resolve(ctx)
	t.check(hero.statuses.size() == 3,"duplication stops at cap")
	op.operation = Op.DETONATE
	op.stack_cap = 0
	op.ailment = F.Freeze
	hero.apply_status(F.Freeze,1)
	op.resolve(ctx)
	t.check(hero.has_status(F.Freeze.id),"detonation ignores utility ailments")

func _caster_formula(field: Field, coefficient: float) -> EffectFormula:
	var input := _value(field)
	input.caster = true
	return _formula(input,coefficient)

func _formula_parameters(t) -> void:
	var damage := DamageEffect.new()
	var skill := F.skill("Formula",damage)
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,foe,skill,sim.events)
	var source := _value(Field.STACKS,F.Bleed)
	foe.apply_status(F.Bleed,0)
	var formula := _formula(source,10)
	var increase := _formula(source,0.3).terms[0]
	increase.operation = FormulaTerm.Operation.INCREASE
	var more := _formula(source,0.4).terms[0]
	more.operation = FormulaTerm.Operation.MORE
	formula.terms = [more,formula.terms[0],increase]
	t.check(is_equal_approx(formula.evaluate(90,ctx),182.0),"add then increase then more, independent of order")
	formula.terms.append(increase)
	formula.terms.append(more)
	t.check(is_equal_approx(formula.evaluate(90,ctx),313.6),"increases sum and more compounds")
	formula.maximum = 200
	t.check(formula.evaluate(90,ctx) == 200 and source.read(hero,foe) == 1,"cap after multiplication and keep raw condition input")
	var rule := AttributeScaling.new()
	rule.weights = {&"Tactics":1.0}
	rule.gain = 0.025
	more.scaling = rule
	increase.scaling = rule
	increase.scaling_mode = FormulaTerm.ScalingMode.FIXED
	increase.coefficient = 0
	damage.amount_formula = formula
	var tuned := skill.prepared({&"Tactics":2})
	var terms := tuned.effects[0].formula().terms
	t.check(is_equal_approx(terms[0].coefficient,0.42) and is_equal_approx(terms[2].coefficient,0.05),"fractional relative and fixed gains tune shared terms once")
	t.check(terms[0] == terms[4] and more.coefficient == 0.4 and increase.coefficient == 0,"private graph preserves sharing and isolates original")
	t.check(tuned.effects[0].describe().contains("42% more"),"describe tuned coefficient without a target estimate")

func _action_parameters(t) -> void:
	var skill := F.skill("Timing",DamageEffect.new(),SkillDefinition.Timing.CAST)
	skill.energy_cost_parameter.formula = _caster_formula(Field.ENERGY,0.415)
	skill.adrenaline_cost_parameter.formula = _caster_formula(Field.ADRENALINE,0.5)
	skill.cast_time_parameter.formula = _caster_formula(Field.ENERGY,-0.01)
	skill.cooldown = 1
	skill.cooldown_parameter.formula = _caster_formula(Field.ENERGY,0.1)
	skill.cooldown_parameter.formula.maximum = 8
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var slot := hero.loadout.slots[0]
	hero.adrenaline = 3
	var q := ActionRules.preview(hero,slot)
	t.check(q.energy == 20 and q.adrenaline == 1 and q.duration == 0.5 and hero.energy == 50,"preview floors costs without payment")
	t.check(sim.start(hero,slot,foe) and hero.energy == 30 and hero.adrenaline == 2 and hero.action.due == 30,"cast and both costs use prepayment values")
	hero.energy = 40
	sim.advance(0.5)
	t.check(slot.remaining == 300,"completion samples current energy")
	t.check(slot.valid_saved_timer(299.5) and not slot.valid_saved_timer(481),"save validates fractional work above base against dynamic maximum")
	slot.work_remaining = 0
	skill.cast_time_parameter.formula = _caster_formula(Field.ENERGY,-1)
	t.check(sim.start(hero,slot,foe) and hero.action.due == sim.state.tick + 1,"zero cast takes one tick")
	hero.energy = 10
	hero.end_action(false)
	t.check(slot.remaining == 120,"interruption samples current energy")
	skill.energy_cost_parameter.formula = _formula(_value(Field.HP),1)
	t.check(not skill.validate().is_empty(),"reject target-based costs")
	skill.energy_cost_parameter.formula = _caster_formula(Field.ENERGY_PAID,1)
	t.check(not skill.validate().is_empty(),"reject circular paid cost")

func _effect_parameters(t) -> void:
	var multi := MultiHitEffect.new()
	multi.count = 0
	multi.hit_count_parameter.formula = _formula(_value(Field.STACKS,F.Bleed),1)
	var strike := HitEffect.new()
	multi.strike = strike
	strike.hit = DamageEffect.new()
	var poison := F.stacks(F.Poison,0,2,1)
	poison.stack_count_parameter.formula = _formula(_value(Field.STACKS,F.Bleed),1)
	poison.duration_parameter.formula = _formula(_value(Field.STACKS,F.Bleed),0.5)
	strike.on_hit = [F.stacks(F.Bleed,1,0,3),poison]
	var skill := F.skill("Echo",multi)
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,foe,skill,sim.events)
	var hp := foe.health
	multi.resolve(ctx)
	t.check(foe.health == hp and foe.statuses.is_empty(),"zero hits skip all strike events")
	for i in 2: foe.apply_status(F.Bleed,0)
	multi.resolve(ctx)
	t.check(foe.health == hp - 20 and Base.new()._count(foe,F.Bleed) == 4,"hit count stays fixed as stacks grow")
	var durations: Array[int] = []
	for stack in foe.statuses:
		if stack.definition == F.Poison: durations.append(stack.duration_ticks)
	t.check(durations == [120,120,150,150,150],"each strike snapshots counts and duration before riders")
	var second := sim.state.units[2]
	var other := EffectContext.new(0,hero,second,skill,sim.events)
	poison.resolve(other)
	t.check(second.statuses.is_empty(),"zero stack count skips application")
	second.apply_status(F.Bleed,0)
	multi.resolve(other)
	t.check(second.health == hp - 10,"hit count sampled separately for each recipient")
	poison.duration_parameter.formula = _formula(_value(Field.STACKS,F.Bleed),-1)
	poison.resolve(other)
	t.check(Base.new()._count(second,F.Poison) == 1,"zero duration never grants a permanent stack")

func _queue_and_save(t) -> void:
	var skill := F.skill("Reserve",DamageEffect.new(),SkillDefinition.Timing.CAST)
	skill.energy_cost = 30
	skill.energy_cost_parameter.formula = _caster_formula(Field.ENERGY,-0.1)
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	t.check(sim.queue_order(0,0,1).is_empty(),"queue with enough energy")
	hero.energy = 10
	sim.step()
	t.check(hero.energy == 10 and not hero.action and not hero.pending,"recheck affordability before committing queued action")

	const Setup = preload("res://party/party_setup.gd")
	const Run = preload("res://party/adventure.gd")
	# Give the isolated catalog a cooldown longer than its static base.
	var catalog := Setup.CATALOG.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ContentCatalog
	var index := Setup.CATALOG.encounters.find(t.ENCOUNTER)
	var setup := Setup.new(catalog.encounters[index],catalog)
	var entry := setup.rules[setup.bars[setup.formation[0]][0]].skill
	entry.cooldown_parameter.formula = _caster_formula(Field.ENERGY,0.1)
	var campaign := Run.new(setup)
	var battle := BattleState.new(campaign.current())
	var slot := battle.units[0].loadout.slots[0]
	var work := BattleState.ticks(slot.definition.cooldown) + 59.5
	slot.work_remaining = work
	battle.outcome = "Victory"
	campaign.resolve(0,battle)
	var saved := campaign.serialize()
	var restored := Run.new(setup)
	t.check(restored.restore(saved),"checkpoint accepts a dynamic cooldown above its base")
	var resumed := BattleState.new(restored.current())
	restored.apply_resources(resumed)
	t.check(resumed.units[0].loadout.slots[0].work_remaining == work,"checkpoint preserves dynamic fractional recharge")

const End = StatusInstance.EndReason
const Role = TriggeredReaction.Role

func _atomic_conversion(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	var op := AilmentOperationEffect.new()
	op.operation = Op.CONVERT
	op.ailment = F.Bleed
	op.destination = F.stacks(F.Burn,1,7,2)
	var original := foe.apply_status(F.Bleed,1,3,4).instance
	var spent := _listen(foe,Hook.STATUS_ENDED,Side.TARGET)
	var applied := _listen(hero,Hook.STATUS_APPLIED,Side.ACTOR)
	op.destination.stack_count_parameter.formula = _formula(_value(Field.MAX_HP),-1)
	op.resolve(ctx)
	t.check(foe.status_index.contains(original) and spent.activations == 0 and applied.activations == 0,"zero conversion count preserves the original without callbacks")
	op.destination.stack_count_parameter.formula = _formula(_value(Field.MAX_HP),1)
	op.destination.duration_parameter.formula = _formula(_value(Field.MAX_HP),-1)
	op.resolve(ctx)
	t.check(foe.status_index.contains(original) and sim.events.is_empty(),"zero conversion lifetime spends nothing")
	op.destination.duration_parameter.formula = null
	op.destination.amount_formula = _formula(_value(Field.STACKS,F.Bleed),3)
	op.resolve(ctx)
	var converted := foe.status_index.first(F.Burn.id)
	t.check(foe.statuses.size() == 1 and converted and converted.potency == 10 and converted.source_id == hero.id,"conversion reads pre-spend values and caps positive counts at one")
	t.check(original.end_reason == End.CONSUMED and spent.activations == 1 and applied.activations == 1,"one consumption and application per exchange")
	foe.clear_temporary()
	var limited := F.Burn.duplicate() as StatusDefinition
	limited.max_stacks = 1
	var source := F.Bleed.duplicate() as StatusDefinition
	source.modifiers = {CombatStat.Type.MAX_HEALTH: 10.0}
	limited.modifiers = {CombatStat.Type.MAX_HEALTH: 10.0}
	op.ailment = source
	op.destination = F.stacks(limited,1,10,8)
	spent.rule.effects = [F.stacks(limited,1,1,2)]
	var initial_hp := foe.max_health
	foe.apply_status(source,1,3,4)
	foe.health = foe.max_health
	op.resolve(ctx)
	converted = foe.status_index.first(limited.id)
	t.check(foe.health == initial_hp + 10,"conversion never clamps HP against an intermediate status set")
	t.check(spent.activations == 2 and converted and converted.potency == 10 and converted.source_id == hero.id,"consumption listener cannot steal the conversion slot")
	foe.clear_temporary()
	original = foe.apply_status(F.Bleed,1,3,4).instance
	for i in BattleContext.MAX_STACKS_PER_TICK: hero.battle.reserve_stack()
	op.resolve(ctx)
	t.check(foe.status_index.contains(original) and spent.activations == 2,"exhausted battle budget preserves conversion source")

func _consumption_retaliation(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var retaliation := _listen(foe,Hook.STATUS_ENDED,Side.TARGET,IndirectDamageEffect.new())
	retaliation.rule.recipient = Role.ACTOR
	hero.health = 1
	foe.apply_status(F.Poison,-1,5,3)
	foe.apply_status(F.Poison,-1,5,3)
	var op := AilmentOperationEffect.new()
	op.operation = Op.DETONATE
	op.ailment = F.Poison
	op.resolve(EffectContext.new(0,hero,foe,null,sim.events))
	t.check(hero.health == 0 and retaliation.activations == 1,"consuming an orphaned stack still has a known actor")
	t.check(foe.health == foe.max_health and foe.status_index.count(F.Poison.id) == 1,"lethal retaliation stops consumption and cancels detonation")

func _missing_expiry_actor(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var retaliation := _listen(hero,Hook.STATUS_ENDED,Side.TARGET,IndirectDamageEffect.new())
	retaliation.rule.recipient = Role.ACTOR
	var explicit := _listen(hero,Hook.STATUS_ENDED,Side.TARGET)
	explicit.rule.condition = _comparison(Role.ACTOR,Field.HP,hero.health)
	var implicit := _listen(hero,Hook.STATUS_ENDED,Side.TARGET)
	implicit.rule.condition = _comparison(-1,Field.HP,hero.health)
	implicit.rule.condition.value.caster = true
	var actor_side := _listen(hero,Hook.STATUS_ENDED,Side.ACTOR)
	var holder := _listen(hero,Hook.STATUS_ENDED,Side.TARGET)
	hero.apply_status(F.Poison,-1,1,1.0/BattleState.HZ)
	sim.step()
	t.check(hero.health == hero.max_health and retaliation.activations == 0 and actor_side.activations == 0,"orphan expiry cannot target or impersonate the holder as actor")
	t.check(explicit.activations == 0 and implicit.activations == 0 and holder.activations == 1,"missing actor blocks caster conditions but preserves holder reactions")
	hero.apply_status(F.Poison,foe.id,1,1.0/BattleState.HZ)
	sim.step()
	t.check(retaliation.activations == 1 and foe.health == foe.max_health - 1,"known expiry actor still receives retaliation")

func _nested_stances(t) -> void:
	for hook in [Hook.STATUS_ENDED,Hook.STATUS_APPLIED]:
		var sim: BattleSimulation = t.duel(Basic)
		var hero := sim.state.units[0]
		var stances: Array[StatusDefinition] = []
		for title in ["First","Second","Third"]:
			var stance := StatusDefinition.flag(StringName(title))
			stance.title = title
			stance.category = StatusDefinition.Category.STANCE
			stance.stacking = StatusDefinition.Stacking.REFRESH
			stance.duration = 6
			stances.append(stance)
		hero.apply_status(stances[0],hero.id)
		var replace := _listen(hero,hook,Side.TARGET,F.stacks(stances[2],1,1,2))
		replace.rule.activation_limit = 1
		var starts := _listen(hero,Hook.STANCE_STARTED,Side.ACTOR)
		var applied := _listen(hero,Hook.STATUS_APPLIED,Side.ACTOR)
		var result := EffectContext.new(0,hero,hero,null,sim.events).apply_status(stances[1])
		t.check(result.instance.end_notified and hero.has_status(stances[2].id) and starts.activations == 1,"nested replacement only starts the surviving stance")
		if hook == Hook.STATUS_ENDED:
			t.check(applied.activations == 1,"already replaced stance skips application callbacks")

func _end_events(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	var guard := preload("res://content/statuses/guard.tres").duplicate() as StatusDefinition
	var rule := TriggeredReaction.new()
	rule.key = &"retaliation"
	rule.trigger = Hook.STATUS_ENDED
	rule.side = Side.TARGET
	rule.self_end_only = true
	rule.recipient = Role.ACTOR
	rule.effects = [IndirectDamageEffect.new()]
	guard.reactions = [rule]
	var barrier := foe.apply_status(guard,1,3).instance
	var heal := HealEffect.new()
	heal.amount = 1
	var passive := _listen(foe,Hook.STATUS_ENDED,Side.TARGET,heal)
	hero.health = 1
	var strikes := MultiHitEffect.new()
	strikes.strike = DamageEffect.new()
	strikes.resolve(ctx)
	t.check(hero.health == 0 and foe.health == 144,"retaliation follows committed damage and cancels the second hit")
	ctx.status_ended(foe,barrier)
	t.check(barrier.triggers[0].activations == 1 and passive.activations == 1,"removed and remaining listeners each fire once")
	sim = t.duel(Basic)
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	ctx = EffectContext.new(0,hero,foe,null,sim.events)
	passive = _listen(foe,Hook.STATUS_ENDED,Side.EITHER,heal)
	foe.apply_status(F.Bleed,0)
	foe.apply_status(F.Bleed,0)
	ctx.cleanse(2)
	t.check(passive.activations == 2,"one cleanse event per removed instance")
	var mark := StatusDefinition.flag(&"marked")
	foe.apply_status(mark,0)
	ctx.hit(3,1,mark.id)
	t.check(passive.activations == 3,"consumption also triggers the listener")
	foe.apply_status(mark,0)
	ctx.hit(3,1,mark.id)
	t.check(passive.activations == 4,"mark consumption notifies the holder")
	var grant := F.grant(&"boost",F.Stat.DAMAGE,1)
	grant.uses = 2
	hero.apply_status(grant,0)
	var uses := _listen(hero,Hook.EMPOWERMENT_CONSUMED,Side.ACTOR,heal)
	var ended := _listen(hero,Hook.STATUS_ENDED,Side.ACTOR,heal)
	var action := ActiveAction.new(hero.loadout.slots[0],1,0,1)
	var self_ctx := EffectContext.new(0,hero,hero,Basic,sim.events,action)
	for i in 2:
		action.modifiers = EmpowermentRuntime.preview(hero,[],false)
		EmpowermentRuntime.consume(hero,action,self_ctx)
		t.check(uses.activations == i+1 and ended.activations == i,"empowerment fires per use and ends on final use")
	self_ctx.apply_status(F.adder().effects[0].status)
	self_ctx.apply_status(F.coiled().effects[0].status)
	t.check(ended.activations == 2,"replacing a stance emits the general end once")
	hero.clear_temporary()
	t.check(ended.activations == 2,"cleanup is silent")

func _comparison(subject: int, field: Field, threshold: float) -> CombatCondition:
	var gate := CombatCondition.new()
	gate.value = _value(field)
	gate.value.subject = subject
	gate.threshold = threshold
	gate.test = CombatCondition.Test.EQUAL
	return gate

func _trigger_roles(t) -> void:
	var skill := F.spell("Wave",1,[])
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var first := sim.state.units[1]
	var second := sim.state.units[2]
	hero.health = 120
	first.health = 100
	second.health = 80
	var action := ActiveAction.new(hero.loadout.slots[0],1,0,1)
	var ctx := EffectContext.new(0,hero,second,skill,sim.events,action)
	var gate := CombatCondition.new()
	gate.test = CombatCondition.Test.ALL
	gate.children = [_comparison(Role.OWNER,Field.HP,second.health),_comparison(Role.ACTOR,Field.HP,120),
		_comparison(Role.TARGET,Field.HP,80),_comparison(Role.ORIGINAL_TARGET,Field.HP,100),
		_comparison(Role.STATUS_SOURCE,Field.HP,120)]
	var listener := _listen(second,Hook.STATUS_APPLIED,Side.TARGET)
	listener.rule.condition = gate
	listener.rule.cooldown = 2
	t.check(listener.rule.validate().is_empty() and not gate.valid(),"explicit subjects are limited to trigger conditions")
	ctx.apply_status(F.Poison,1)
	t.check(listener.activations == 1,"secondary target, source and original target resolve separately")
	var missing := CombatCondition.new()
	missing.test = CombatCondition.Test.NOT
	missing.children = [_comparison(Role.STATUS_SOURCE,Field.HP,0)]
	var loss := _listen(second,Hook.DAMAGE_TAKEN,Side.TARGET)
	loss.rule.cooldown = 1
	loss.rule.condition = missing
	ctx.indirect_damage(2)
	t.check(loss.activations == 0 and loss.remaining == 0,"NOT cannot turn an absent source into a match or spend cooldown")
	var any := CombatCondition.new()
	any.test = CombatCondition.Test.ANY
	any.children = [missing,_comparison(-1,Field.EVENT_AMOUNT,3)]
	loss.rule.condition = any
	ctx.indirect_damage(3)
	t.check(loss.activations == 1 and loss.remaining == BattleState.HZ,"ANY can match an independent event amount")
	listener.rule.condition = any
	t.check(not listener.rule.validate().is_empty(),"application hooks cannot read a damage amount")

func _checkpoint_guards(t) -> void:
	var catalog := preload("res://content/catalog.tres").duplicate() as ContentCatalog
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	for data in [F.Poison,F.Burn,F.Bleed,F.Freeze,preload("res://content/statuses/blind.tres"),preload("res://content/statuses/mark.tres"),preload("res://content/statuses/withering_hex.tres")]:
		var timed := StatusInstance.new(data,0,1,0.5,1).snapshot("hero")
		t.check(BattleState.valid_statuses({"hero":[timed]},catalog,["hero"]),data.title + " accepts a positive duration override")
		timed.duration = 0
		timed.remaining = 0
		t.check(not BattleState.valid_statuses({"hero":[timed]},catalog,["hero"]),data.title + " rejects a permanent checkpoint")
		t.check(not hero.apply_status(data,0,1,0).applied,data.title + " cannot create an unrestorable timer")
	for data in [preload("res://content/statuses/guard.tres")]:
		var untimed := hero.apply_status(data,0,1).instance.snapshot("hero")
		t.check(untimed.duration == 0 and BattleState.valid_statuses({"hero":[untimed]},catalog,["hero"]),data.title + " retains its untimed default")
	var stun := StatusDefinition.flag(&"timed_stun")
	stun.stuns = true
	stun.duration = 2
	catalog.statuses = catalog.statuses.duplicate()
	catalog.statuses.append(stun)
	var stack := StatusInstance.new(stun,0,0,2,1).snapshot("hero")
	var saved := {"hero":[stack]}
	t.check(BattleState.valid_statuses(saved,catalog,["hero"]),"timed stun can be restored")
	stack.remaining = 0
	stack.duration = 0
	t.check(not BattleState.valid_statuses(saved,catalog,["hero"]),"permanent stun cannot be restored")
	var rule := TriggeredReaction.new()
	rule.key = &"limited"
	rule.trigger = Hook.STATUS_ENDED
	rule.effects = [HealEffect.new()]
	rule.activation_limit = 1
	stun.reactions = [rule]
	stack.duration = 120
	stack.remaining = 120
	stack.triggers["limited"] = [2,0]
	t.check(not BattleState.valid_statuses(saved,catalog,["hero"]),"saved trigger cannot exceed activation limit")
	var skill := F.spell("Rebuild",1,[])
	skill.cooldown = 6
	skill.cooldown_parameter.scaling = AttributeScaling.new()
	var slot := SkillSlotState.new(skill)
	var work := BattleState.ticks(8) + 0.5
	t.check(slot.valid_saved_timer(work),"old timer can exceed newly tuned duration")
	slot.work_remaining = work
	slot.advance_cooldown(480)
	t.check(slot.work_remaining == 0.5 and not slot.is_ready(),"partial tick survives a shorter cooldown")
	slot.advance_cooldown(1)
	t.check(slot.is_ready(),"cooldown finishes on original tick")
	slot.start_cooldown()
	t.check(slot.work_remaining == BattleState.ticks(6),"next use gets updated duration")
	var unit := CombatantDefinition.new()
	unit.basic_attack = Basic
	var preset := SkillRule.new()
	preset.skill = skill
	unit.priorities = [preset,preset]
	unit.copy_ids = [&"one",&"two"]
	var member := CombatantState.new(unit,0,false)
	var timers := {"basic":0,"copy/one":work,"copy/two":1.5}
	t.check(SkillSlotState.valid_bindings(timers,member),"two copies accept independent fractional work")
	timers.erase("copy/one")
	timers["copy/three"] = work
	t.check(not SkillSlotState.valid_bindings(timers,member),"unknown copy cannot replace a missing binding")
	for invalid in [-1,INF,NAN,"120"]:
		t.check(not slot.valid_saved_timer(invalid),"reject malformed cooldown")

func _lethal_transitions(t) -> void:
	var capacity := StatusDefinition.flag(&"capacity")
	capacity.modifiers[CombatStat.Type.MAX_HEALTH] = 100
	var damage := DamageEffect.new()
	damage.amount = 160
	damage.bonus_status = capacity
	damage.consume = true
	var skill := F.skill("Consume",damage,SkillDefinition.Timing.CAST)
	var sim := Base.new()._fight(t,[skill])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	foe.apply_status(capacity,1)
	foe.health = 200
	var kills := _listen(hero,Hook.KILL,Side.ACTOR,GuardEffect.new())
	sim.start(hero,hero.loadout.slots[0],foe)
	var action := hero.action
	sim.advance(1)
	var hit := action.result.recipient(1).hits[0]
	t.check(foe.health == 0 and sim.state.outcome == "Victory","consume capacity before committing health loss")
	t.check(hit.lethal and hit.amount == 150 and hit.overkill == 10 and action.result.damage == 150,"health cap, hit and action agree")
	t.check(kills.activations == 1 and Base.new()._events(sim,BattleEvent.DEFEAT).size() == 1,"one lethal transition")

	for hook in [Hook.HIT_ATTEMPT,Hook.DAMAGE_TAKEN]:
		skill = F.spell("Strike",10,[F.stacks(F.Bleed,1,1,5)])
		sim = Base.new()._fight(t,[skill])
		hero = sim.state.units[0]
		hero.health = 1
		foe = sim.state.units[1]
		var retaliation := _listen(foe,hook,Side.TARGET,IndirectDamageEffect.new())
		retaliation.rule.recipient = TriggeredReaction.Role.ACTOR
		sim.start(hero,hero.loadout.slots[0],foe)
		action = hero.action
		sim.advance(0.5)
		t.check(sim.state.outcome == "Defeat" and action.result.phase == ActionResult.Phase.CANCELLED,"death cancels the in-flight action")
		t.check(foe.health == (150 if hook == Hook.HIT_ATTEMPT else 140) and not foe.has_status(F.Bleed.id),"no posthumous damage or riders")
		t.check(Base.new()._events(sim,BattleEvent.HIT).size() == (0 if hook == Hook.HIT_ATTEMPT else 1),"only committed hits are logged")

func _stack_safety(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	hero.definition.instance_id = &"tester"
	var foe := sim.state.units[1]
	var copy := AilmentOperationEffect.new()
	copy.operation = Op.DUPLICATE
	copy.ailment = F.Poison
	var listener := _listen(hero,Hook.AILMENT_TICK,Side.TARGET,copy)
	listener.rule.activation_limit = 1
	hero.apply_status(F.Poison,1,3,1.0)
	sim.advance(3.0)
	var saved := {}
	sim.state.save_statuses(saved)
	t.check(listener.activations == 1 and hero.health == 147 and hero.statuses.is_empty(),"no duplicate on final periodic tick")
	t.check(BattleState.valid_statuses(saved,preload("res://content/catalog.tres"),["tester"]),"expiry leaves a valid save")
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	var heal := HealEffect.new()
	heal.amount = 1
	var on_loss := _listen(foe,Hook.DAMAGE_TAKEN,Side.TARGET,heal)
	var stacks := F.stacks(F.Poison,1,0,1)
	stacks.stack_count_parameter.formula = _formula(_value(Field.MAX_HP),100000)
	stacks.resolve(ctx)
	t.check(foe.statuses.size() == ApplyStatusEffect.MAX_APPLICATIONS,"one effect is bounded")
	ctx.indirect_damage(5)
	t.check(on_loss.activations == 1 and foe.health == 146,"passive cannot be starved by periodic listeners")
	stacks.resolve(ctx)
	stacks.resolve(ctx)
	t.check(foe.statuses.size() == CombatantState.MAX_INDEPENDENT_STACKS,"multiple effects share a recipient safety limit")
	foe.clear_temporary()
	var growing := F.stacks(F.Poison,1,0,1)
	growing.stack_count_parameter.formula = _formula(_value(Field.STACKS,F.Poison),1)
	var strike := HitEffect.new()
	strike.hit = DamageEffect.new()
	strike.on_hit = [growing]
	var flurry := MultiHitEffect.new()
	flurry.count = 12
	flurry.strike = strike
	flurry.resolve(ctx)
	t.check(foe.statuses.size() == CombatantState.MAX_INDEPENDENT_STACKS,"exponential poison growth stops during a multi-hit skill")
	foe.clear_temporary()
	var limited := F.Poison.duplicate() as StatusDefinition
	limited.max_stacks = 3
	stacks.status = limited
	stacks.resolve(ctx)
	t.check(foe.statuses.size() == 3 and not foe.apply_status(limited,0).applied,"authored stack limit also applies outside skill resolution")
	foe.apply_status(F.Bleed,0)
	var convert := AilmentOperationEffect.new()
	convert.operation = Op.CONVERT
	convert.ailment = F.Bleed
	convert.destination = F.stacks(limited,1,1,1)
	convert.resolve(ctx)
	t.check(foe.has_status(F.Bleed.id),"conversion preserves the source when the destination is full")
	for i in BattleContext.MAX_STACKS_PER_TICK: hero.battle.reserve_stack()
	t.check(not hero.apply_status(F.Bleed,1).applied,"same-tick churn has a battle budget")
	sim.step()
	t.check(hero.apply_status(F.Bleed,1).applied,"independent stack budget resets next tick")

func _all_anchor(t) -> void:
	var skill := F.skill("Wave",DamageEffect.new(),SkillDefinition.Timing.CAST)
	skill.targeting.pattern = TargetSelector.Pattern.ALL
	skill.activation_requirement = CombatCondition.new()
	skill.activation_requirement.value = _value(Field.STACKS,F.Bleed)
	var sim := Base.new()._fight(t,[skill],2)
	var hero := sim.state.units[0]
	var first := sim.state.units[1]
	var second := sim.state.units[2]
	second.apply_status(F.Bleed,0)
	var command := ActionRules.command(hero,hero.loadout.slots[0])
	t.check(command.anchor == second and PriorityAI.new().choose(hero,sim.state).target == second,"group skill selects legal anchor")
	t.check(sim.queue_order(0,0,-1).is_empty() and hero.pending.target_id == 2,"manual group order uses same anchor")
	second.remove_status(F.Bleed.id)
	first.apply_status(F.Bleed,0)
	sim.step()
	t.check(hero.action and hero.action.target_id == 1 and hero.action.target_ids.size() == 2,"queued group rechecks anchor without restricting recipients")

func _scaling_safety(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	var formula := _formula(_value(Field.MAX_HP),-0.02)
	var term := formula.terms[0]
	term.operation = FormulaTerm.Operation.MORE
	formula.terms.append(term)
	t.check(formula.evaluate(100,ctx) == 0,"two excessive reductions cannot multiply back to positive")
	term.operation = FormulaTerm.Operation.INCREASE
	t.check(formula.evaluate(-100,ctx) == 0,"negative increase multiplier is bounded independently")
	var scale := AttributeScaling.new()
	scale.weights[&"Tactics"] = 1.0
	var burn := F.stacks(F.Burn,1,2,-1)
	var bleed := F.stacks(F.Bleed,1,2,-1)
	burn.duration_parameter.scaling = scale
	bleed.duration_parameter = burn.duration_parameter
	var skill := F.skill("Shared",burn)
	skill.effects.append(bleed)
	var prepared := skill.prepared({&"Tactics":10})
	t.check(prepared.effects[0].lifetime() == 6 and prepared.effects[1].lifetime() == 20,"scaled inherited durations stay owner-specific")
	t.check(burn.duration_parameter.base == -1 and bleed.duration_parameter == burn.duration_parameter,"source graph remains shared")
	var payload := HealEffect.new()
	payload.amount = 0
	payload.amount_formula = _formula(_value(Field.EVENT_AMOUNT),0.25)
	payload.amount_formula.terms[0].scaling = scale
	var rule := TriggeredReaction.new()
	rule.key = &"heal"
	rule.trigger = Hook.DAMAGE_TAKEN
	rule.side = Side.TARGET
	rule.effects = [payload]
	var status := StatusDefinition.flag(&"recovery")
	status.reactions = [rule]
	skill = F.skill("Recovery",F.stacks(status,1,0,5))
	prepared = skill.prepared({&"Tactics":10})
	t.check(not skill.scaling_description().is_empty() and skill.all_scalings().size() == 1 and payload.amount_formula.terms[0].coefficient == 0.25,"trigger scaling discovered without changing source")
	prepared.effects[0].resolve(ctx)
	ctx.indirect_damage(20)
	t.check(foe.health == 140,"prepared status reaction heals half the damage")
	var snapshot := foe.statuses[0].snapshot("hero")
	var restored := StatusInstance.from_snapshot(snapshot,status,0)
	foe.restore_statuses([restored])
	ctx.indirect_damage(20)
	t.check(foe.health == 130,"restored reaction retains rank snapshot")
	var unit := CombatantDefinition.new()
	unit.basic_attack = Basic
	unit.passive = ProfessionDefinition.Passive.new()
	unit.passive.reactions = [rule]
	unit.ranks = {&"Tactics":10}
	var owner := CombatantState.new(unit,2,false)
	EffectContext.new(0,hero,owner,null,sim.events).indirect_damage(20)
	t.check(owner.health == 140 and payload.amount_formula.terms[0].coefficient == 0.25,"passive uses its owner's ranks on a private copy")
