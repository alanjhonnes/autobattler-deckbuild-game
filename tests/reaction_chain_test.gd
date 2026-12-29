extends RefCounted

const Catalog = preload("res://content/catalog.tres")
const Sandbox = preload("res://app/dev/sandbox_setup.gd")
const Mark = preload("res://content/statuses/mark.tres")
const Blind = preload("res://content/statuses/blind.tres")

class NestedHit extends CombatReaction:
	var count := 0
	func react(hook: Hook, ctx: EffectContext, _result: Variant) -> void:
		if hook == Hook.HIT_RESOLVED:
			count += 1
			ctx.hit(2,0,&"")

class Install extends CombatReaction:
	var definition: StatusDefinition
	var refresh := false
	func react(hook: Hook, ctx: EffectContext, _result: Variant) -> void:
		if hook == Hook.HIT_RESOLVED and (refresh or not ctx.has_status(definition.id)):
			ctx.apply_status(definition)

class Count extends StatusBehavior:
	var count := 0
	func react(hook: CombatReaction.Hook, _ctx: EffectContext, _status: StatusInstance, _id: int, _result: Variant) -> void:
		if hook == CombatReaction.Hook.HIT_RESOLVED: count += 1

func run(t) -> bool:
	_nested(t)
	_wide_event(t)
	_reactions(t)
	_copy(t)
	_passive_reset(t)
	_statuses(t)
	_validation(t)
	return true

func _wide_event(t) -> void:
	var sim: BattleSimulation = t.duel(preload("res://content/skills/basic_attack.tres"))
	var actor := sim.state.units[0]
	var holder := sim.state.units[1]
	var ctx := EffectContext.new(0,actor,holder,null,sim.events)
	var rule := TriggeredReaction.new()
	rule.key = &"recover"
	rule.trigger = CombatReaction.Hook.DAMAGE_TAKEN
	rule.side = TriggeredReaction.Side.TARGET
	rule.effects = [HealEffect.new()]
	var status := StatusDefinition.flag(&"stacked_recovery")
	status.stacking = StatusDefinition.Stacking.INDEPENDENT
	status.reactions = [rule]
	for i in CombatantState.MAX_INDEPENDENT_STACKS:
		holder.apply_status(status,actor.id)
	var passive := ReactionState.new(rule)
	holder.passive_states.append(passive)
	var nested := TriggeredReaction.new()
	nested.key = &"secondary_damage"
	nested.trigger = CombatReaction.Hook.AFTER_HIT
	nested.recipient = TriggeredReaction.Role.TARGET
	nested.effects = [IndirectDamageEffect.new()]
	actor.passive_states.append(ReactionState.new(nested))
	ctx.indirect_damage(1)
	t.check(holder.statuses.size() == CombatantState.MAX_INDEPENDENT_STACKS and holder.statuses.all(func(stack): return stack.triggers[0].activations == 1),"every stack receives the damage event")
	t.check(passive.activations == 1,"a full stack list cannot starve a passive")
	actor.notify(CombatReaction.Hook.AFTER_HIT,ctx)
	t.check(holder.statuses.all(func(stack): return stack.triggers[0].activations == 2) and passive.activations == 2,"nested damage also reaches every stack and the passive")

func _nested(t) -> void:
	var drain := preload("res://content/skills/life_drain.tres")
	var sim: BattleSimulation = t.duel(drain)
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var nested := NestedHit.new()
	actor.reactions.append(nested)
	actor.health = 40
	sim.start(actor,actor.loadout.slots[0],target)
	var action := actor.action
	sim.advance(1)
	t.check(actor.health == 52 and target.health == 124,"Life Drain heals from original hit")
	t.check(nested.count == 1 and action.result.damage == 24 and action.result.healing == 12,"isolate nested hit and stop recursion")
	var install := Install.new()
	var behavior := Count.new()
	install.definition = StatusDefinition.flag(&"temporary")
	install.definition.behaviors = [behavior]
	install.definition.stacking = StatusDefinition.Stacking.REFRESH
	actor.reactions.assign([install])
	var ctx := EffectContext.new(0,actor,target,null,[])
	ctx.hit(1,0,&"")
	t.check(behavior.count == 0,"listener cannot see installing hit")
	ctx.hit(1,0,&"")
	t.check(behavior.count == 1,"listener sees next hit")
	install.refresh = true
	ctx.hit(1,0,&"")
	t.check(behavior.count == 1,"refreshed listener invalidates the old event")
	actor.reactions.clear()
	var retaliation := TriggeredReaction.new()
	retaliation.key = &"respond"
	retaliation.side = TriggeredReaction.Side.TARGET
	retaliation.trigger = CombatReaction.Hook.HIT_RESOLVED
	retaliation.recipient = TriggeredReaction.Role.ACTOR
	retaliation.effects = [DamageEffect.new()]
	var thorn := StatusDefinition.flag(&"thorn")
	thorn.reactions = [retaliation]
	actor.apply_status(thorn,0)
	target.apply_status(thorn,1)
	var before := actor.health
	var initial := target.health
	ctx.hit(1,0,&"")
	t.check(actor.health == before - 10 and target.health == initial - 11,"two retaliators share ancestry across units")
	actor.clear_temporary()
	target.clear_temporary()
	var recovery := Sandbox.EXAMPLES[2].effects[0].status.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as StatusDefinition
	recovery.stacking = StatusDefinition.Stacking.INDEPENDENT
	var first := actor.apply_status(recovery,0).instance
	ctx.hit(1,0,&"")
	var second := actor.apply_status(recovery,0).instance
	ctx.hit(1,0,&"")
	t.check(first.triggers[0].activations == 1 and second.triggers[0].activations == 1,"independent trigger budgets")

func _reactions(t) -> void:
	var setup := Sandbox.new()
	setup.restore(setup.demonstration(0))
	var sim := BattleSimulation.new(setup.snapshot(),t.Passive.new())
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var rule := TriggeredReaction.new()
	rule.trigger = CombatReaction.Hook.EMPOWERMENT_CONSUMED
	rule.conditions = [TriggeredReaction.Condition.CONSUMED]
	rule.status = Sandbox.EXAMPLES[0].effects[0].status
	rule.required_tags = [GameplayTag.SPELL]
	rule.key = &"grant"
	var heal := HealEffect.new()
	heal.amount = 2
	rule.effects = [heal,heal]
	rule.activation_limit = 1
	var state := ReactionState.new(rule)
	actor.passive_states.append(state)
	actor.health = 50
	sim.start(actor,actor.loadout.slots[0],actor)
	sim.start(actor,actor.loadout.slots[1],target)
	t.check(actor.health == 54 and state.activations == 1,"one consumption trigger, two neutral payloads")
	var stance := preload("res://content/skills/arcane_acceleration.tres")
	var data := preload("res://content/units/sorcerer.tres").duplicate() as CombatantDefinition
	data.passive = preload("res://content/passives/afterglow.tres")
	var slot := SkillRule.new()
	slot.skill = stance
	data.priorities = [slot,slot]
	var fight := EncounterDefinition.new()
	fight.party = [data]
	fight.enemies = [data]
	sim = BattleSimulation.new(fight,t.Passive.new())
	actor = sim.state.units[0]
	actor.loadout.slots[1].start_cooldown()
	sim.start(actor,actor.loadout.slots[0],actor)
	sim.advance(6)
	t.check(actor.loadout.slots[0].remaining == 540 and actor.loadout.slots[1].remaining == 420,"Afterglow excludes only the source binding")
	var renewal := preload("res://content/skills/arcane_renewal.tres").private_copy()
	renewal.id = &"different_skill"
	sim = t.duel(renewal)
	actor = sim.state.units[0]
	actor.health = 40
	t.check(sim.start(actor,actor.loadout.slots[0],actor) and actor.health == 40,"Renewal excludes the applying activation regardless of ID")

func _copy(t) -> void:
	var skill := SkillDefinition.new()
	var shared := preload("res://tests/fixtures/shared_damage.tres")
	var hit := HitEffect.new()
	hit.hit = shared
	var mark := ApplyStatusEffect.new()
	mark.status = Mark
	var blind := ApplyStatusEffect.new()
	blind.status = Blind
	hit.on_hit = [mark,blind]
	skill.effects = [hit,shared]
	var a := skill.private_copy()
	var b := skill.private_copy()
	a.tune({"Strength":10})
	b.tune({"Strength":20})
	t.check(shared.amount == 10 and a.effects[1].amount == 20 and b.effects[1].amount == 30,"external resource isolation")
	t.check(a.effects[0].hit == a.effects[1] and a.occurrences().count(a.effects[1]) == 2,"shared effect scales once, executes twice")
	t.check(skill.relationships()[&"produces"] == [Mark.id,Blind.id],"all nested relationships")
	var sandbox := Sandbox.new()
	sandbox.restore(sandbox.demonstration(0))
	var warden := sandbox.teams[1][0] as Dictionary
	warden.skills[0] = "replenishing_strike"
	warden.hp = 50
	var sim := BattleSimulation.new(sandbox.snapshot(),t.Passive.new())
	sandbox.apply(sim.state)
	var actor := sim.state.units[1]
	var initial := actor.health
	sim.start(actor,actor.loadout.slots[0],sim.state.units[0])
	sim.advance(3)
	t.check(actor.health == initial + 10 and not sim.state.units[0].has_status(&"Poison"),"nested basic attack does not leak riders")

func _statuses(t) -> void:
	var skill := preload("res://content/skills/purify.tres").private_copy()
	skill.targeting.pattern = TargetSelector.Pattern.ALL
	var unit := CombatantDefinition.new()
	var rule := SkillRule.new()
	rule.skill = skill
	unit.basic_attack = preload("res://content/skills/basic_attack.tres")
	unit.priorities = [rule]
	var encounter := EncounterDefinition.new()
	encounter.party = [unit,unit]
	encounter.enemies = [unit]
	var sim := BattleSimulation.new(encounter,t.Passive.new())
	var actor := sim.state.units[0]
	var ally := sim.state.units[1]
	t.check(not ActionRules.command(actor,actor.loadout.slots[0]).allowed(),"command bar requires a cleanse recipient")
	var dot := preload("res://content/statuses/poison.tres").duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as StatusDefinition
	dot.behaviors[0].interval = 0.5
	ally.apply_status(dot,2,3,2)
	sim.advance(1)
	t.check(ActionRules.command(actor,actor.loadout.slots[0]).allowed(),"command bar enables a group cleanse for another ally")
	t.check(ally.health == 147,"fractional interval retains authored rate")
	t.check(PriorityAI.new().choose(actor,sim.state).slot == actor.loadout.slots[0] and sim.queue_skill(0,0,0).is_empty(),"group gate shared by AI and manual order")
	sim.advance(0.4)
	t.check(ally.statuses.is_empty() and sim.events.back().category == StatusDefinition.Category.AILMENT,"cleanse skips healthy anchor")

func _validation(t) -> void:
	var skill := SkillDefinition.new()
	t.check(not skill.validate().is_empty(),"empty effect list")
	var hit := HitEffect.new()
	hit.hit = HealEffect.new()
	skill.effects = [hit]
	t.check(not skill.validate().is_empty(),"invalid hit producer")
	var damage := DamageEffect.new()
	damage.key = &"duplicate"
	skill.effects = [damage,damage.duplicate()]
	t.check(not skill.validate().is_empty(),"duplicate effect keys")
	skill.effects = [damage]
	skill.visual.audio_family = &"invalid"
	t.check(not skill.validate().is_empty(),"unknown presentation value")
	var rule := TriggeredReaction.new()
	rule.key = &"example"
	rule.effects = [damage]
	t.check(not rule.validate().is_empty(),"missing trigger")
	rule.trigger = CombatReaction.Hook.HIT_RESOLVED
	rule.activation_limit = -1
	t.check(not rule.validate().is_empty(),"negative limit")
	rule.activation_limit = 0
	rule.required_tags = [GameplayTag.ATTACK]
	rule.excluded_tags = [GameplayTag.ATTACK]
	t.check(not rule.validate().is_empty(),"conflicting tags")

func _passive_reset(t) -> void:
	var unit := CombatantDefinition.new()
	unit.basic_attack = preload("res://content/skills/basic_attack.tres")
	unit.passive = ProfessionDefinition.Passive.new()
	unit.passive.reactions = [Sandbox.EXAMPLES[2].effects[0].status.reactions[0]]
	var fight := EncounterDefinition.new()
	fight.party = [unit]
	fight.enemies = [unit]
	var first := BattleState.new(fight)
	var actor := first.units[0]
	var rule := actor.passive_states[0]
	var ctx := EffectContext.new(0,actor,first.units[1],null,[])
	ctx.hit(1,0,&"")
	t.check(rule.activations == 1 and rule.remaining == 120,"passive starts its own trigger clock")
	first.outcome = "Victory"
	var next := BattleState.new(fight)
	next.carry_party_from(first)
	var fresh := next.units[0].passive_states[0]
	t.check(fresh != rule and fresh.ready() and fresh.activations == 0,"new battle resets equipped passive")
