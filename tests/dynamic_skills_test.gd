extends RefCounted

const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Base = preload("res://tests/combat_mechanics_test.gd")
const Hook = CombatReaction.Hook
const Field = CombatValue.Field
const Op = AilmentOperationEffect.Operation
const Side = TriggeredReaction.Side
const Basic = preload("res://content/skills/basic_attack.tres")

func run(t) -> bool:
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
	value.coefficient = multiplier
	formula.terms = [value]
	return formula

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
	t.check(ticks.activations == 2 and loss.activations == 2 and foe.health == 144,"separate periodic events")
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
