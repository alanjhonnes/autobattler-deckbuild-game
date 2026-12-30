extends RefCounted

const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Basic = preload("res://content/skills/basic_attack.tres")
const Policy = StatusDefinition.Stacking
const Hook = CombatReaction.Hook
const Stat = CombatStat.Type

func run(t) -> bool:
	_expiry_listeners(t)
	_replace(t)
	_merges(t)
	_rotate(t)
	_credit(t)
	_indexes(t)
	_modes(t)
	return true

func _expiry_listeners(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var holder := sim.state.units[1]
	var data := StatusDefinition.flag(&"departure")
	data.stacking = Policy.INDEPENDENT
	var own := _rule(Hook.STATUS_ENDED)
	own.self_end_only = true
	data.reactions = [own]
	var stacks: Array[StatusInstance] = []
	for i in 128:
		stacks.append(holder.apply_status(data,0,1,1.0/BattleState.HZ).instance)
	t.check(holder.status_index.listeners(Hook.STATUS_ENDED).is_empty(),"self-only departures do not subscribe to other removals")
	var watcher := StatusDefinition.flag(&"watcher")
	var observe := _rule(Hook.STATUS_ENDED)
	observe.key = &"observe"
	watcher.reactions = [own,observe]
	var live := holder.apply_status(watcher,0).instance
	t.check(holder.status_index.listeners(Hook.STATUS_ENDED) == [live],"a mixed status still observes other removals")
	sim.step()
	t.check(stacks.all(func(stack): return stack.triggers[0].activations == 1),"every expiring stack reacts to its own removal exactly once")
	t.check(live.triggers[0].activations == 0 and live.triggers[1].activations == stacks.size(),"mixed listener only runs its observing rule for sibling expiry")

const Setup = preload("res://party/party_setup.gd")
const Adventure = preload("res://party/adventure.gd")
const Story = preload("res://story/campaign.gd")
const Expedition = preload("res://expedition/run.gd")

func _modes(t) -> void:
	var buff := StatusDefinition.flag(&"extended_buff")
	buff.duration = 3
	buff.category = StatusDefinition.Category.BUFF
	buff.stacking = Policy.EXTEND_DURATION
	buff.max_duration = 8
	var rotated := F.Poison.duplicate() as StatusDefinition
	rotated.id = &"rotated_poison"
	rotated.max_stacks = 2
	rotated.at_limit = StatusDefinition.AtLimit.REFRESH_OLDEST
	var catalog: ContentCatalog = Setup.CATALOG
	var original := catalog.statuses
	catalog.statuses = original.duplicate()
	catalog.statuses.append_array([buff,rotated])
	_round_trips(t,buff,rotated)
	catalog.statuses = original

func _seed(state: BattleState, buff: StatusDefinition, poison: StatusDefinition) -> void:
	var hero := state.units[0]
	hero.apply_status(buff,0,4)
	hero.apply_status(buff,1,3)
	for amount in [1,2,3]: hero.apply_status(poison,0,amount)
	hero.loadout.slots[0].work_remaining = 1.5
	state.outcome = "Victory"

func _check_resume(t, state: BattleState, buff: StatusDefinition, poison: StatusDefinition) -> void:
	var hero := state.units[0]
	var merged := hero.status_index.first(buff.id)
	t.check(merged and merged.remaining == 360 and merged.extension_ticks == 180 and merged.potency == 4 and merged.source_id == 0,"extended buff keeps owner and timer across save")
	t.check(hero.loadout.slots[0].work_remaining == 1.5,"fractional recharge preserved with stacked statuses")
	t.check(hero.status_value(poison.id) == 2,"rotation order survives save")
	hero.apply_status(poison,0,4)
	var ctx := EffectContext.new(0,hero,hero,null,[])
	ctx.cleanse(1)
	t.check(hero.status_value(poison.id) == 3 and hero.status_index.count(poison.id) == 1,"resume rotation then cleanse the newest stack")

func _round_trips(t, buff: StatusDefinition, poison: StatusDefinition) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	var run := Adventure.new(setup)
	var state := BattleState.new(run.current())
	_seed(state,buff,poison)
	run.resolve(0,state)
	var next := Adventure.new(setup)
	t.check(next.restore(JSON.parse_string(JSON.stringify(run.serialize()))),"Adventure accepts merged and rotated statuses")
	state = BattleState.new(next.current())
	next.apply_resources(state)
	_check_resume(t,state,buff,poison)

	var story := Story.new()
	story.start("Warrior")
	story.quest()
	story.deploy("road",["Hero"],"vault")
	state = BattleState.new(story.encounter())
	_seed(state,buff,poison)
	story.resolve(story.data.attempt,state)
	story.data = JSON.parse_string(JSON.stringify(story.data))
	t.check(story.valid(story.data),"Story accepts merged and rotated statuses")
	state = BattleState.new(story.encounter())
	story.prepare(state)
	_check_resume(t,state,buff,poison)

	var game := Expedition.new()
	game.start(17,32,0,[0,2],"Warrior")
	game.commit(1)
	state = BattleState.new(game.battle(1))
	_seed(state,buff,poison)
	game.resolve(state)
	game.claim(game.offers[0])
	var expedition := Expedition.new()
	t.check(expedition.restore(JSON.parse_string(JSON.stringify(game.snapshot()))),"Expedition accepts merged and rotated statuses")
	state = BattleState.new(expedition.battle(1))
	expedition.party.apply(state)
	_check_resume(t,state,buff,poison)

func _rule(hook: Hook) -> TriggeredReaction:
	var rule := TriggeredReaction.new()
	rule.key = &"probe"
	rule.trigger = hook
	rule.side = TriggeredReaction.Side.EITHER
	rule.effects = [HealEffect.new()]
	return rule

func _replace(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var holder := sim.state.units[1]
	var ctx := EffectContext.new(0,sim.state.units[0],holder,null,sim.events)
	var guard := preload("res://content/statuses/guard.tres").duplicate() as StatusDefinition
	guard.stacking = Policy.REPLACE_WEAKER
	var rule := _rule(Hook.DAMAGE_TAKEN)
	rule.preserve_on_refresh = true
	guard.reactions = [rule]
	var ends := ReactionState.new(_rule(Hook.STATUS_ENDED))
	holder.passive_states.append(ends)
	var initial := holder.apply_status(guard,1,20,4).instance
	initial.triggers[0].activations = 2
	var version := initial.version
	t.check(not ctx.apply_status(guard,10,10).applied and not ctx.apply_status(guard,20,4).applied,"weaker and tied applications rejected")
	t.check(initial.version == version and initial.source_id == 1,"ties leave source and version unchanged")
	var win := ctx.apply_status(guard,20,8)
	t.check(win.refreshed and win.instance == initial and initial.source_id == 0 and initial.remaining == 480,"longer tie refreshes in place")
	t.check(initial.triggers[0].activations == 2 and ends.activations == 0,"refresh preserves selected counters without departure")
	t.check(ctx.apply_status(guard,30,2).refreshed and initial.remaining == 120 and initial.potency == 30,"stronger shorter guard wins")
	t.check(ctx.apply_status(guard,30,0).refreshed and not ctx.apply_status(guard,30,20).applied,"untimed guard wins duration tie")

func _merges(t) -> void:
	for policy in [Policy.EXTEND_DURATION,Policy.ADD_POTENCY]:
		var sim: BattleSimulation = t.duel(Basic)
		var caster := sim.state.units[0]
		var holder := sim.state.units[1]
		var ctx := EffectContext.new(0,caster,holder,null,sim.events)
		var data := F.Burn.duplicate() as StatusDefinition
		data.stacking = policy
		data.max_duration = 6
		data.max_potency = 15
		var stack := holder.apply_status(data,1,10,3).instance
		stack.elapsed = 59
		stack.remaining -= 59
		stack.skill_id = &"original"
		stack.binding_id = &"copy/original"
		var listener := ReactionState.new(_rule(Hook.STATUS_APPLIED))
		listener.rule.conditions = [TriggeredReaction.Condition.REFRESHED]
		listener.rule.side = TriggeredReaction.Side.ACTOR
		caster.passive_states.append(listener)
		var result := ctx.apply_status(data,6,4)
		var extend: bool = policy == Policy.EXTEND_DURATION
		t.check(result.refreshed and result.instance == stack and listener.activations == 1,"merge credits incoming caster")
		t.check(stack.potency == (10 if extend else 15) and stack.remaining == (360 if extend else 240),"merge uses correct duration and potency")
		ctx.apply_status(data,20,10)
		ctx.apply_status(data,20,2)
		t.check(stack.remaining == 360 and stack.elapsed == 59 and listener.activations == 3,"both caps still dispatch and preserve tick phase")
		t.check(stack.source_id == 1 and stack.skill_id == &"original" and stack.binding_id == &"copy/original","original ownership survives merges")
		var snapshot := stack.snapshot("hero")
		var catalog := ContentCatalog.new()
		catalog.statuses = [data]
		t.check(BattleState.valid_statuses({"hero":[snapshot]},catalog,["hero"]),"merged checkpoint valid")
		holder.restore_statuses([StatusInstance.from_snapshot(snapshot,data,1)])
		sim.step()
		t.check(holder.health == 150 - stack.potency and holder.statuses[0].remaining == 359,"restored merge ticks on original schedule")
		snapshot.potency = 16
		t.check(not BattleState.valid_statuses({"hero":[snapshot]},catalog,["hero"]),"checkpoint rejects excess potency")
		holder.clear_temporary()
		var first := holder.apply_status(data,0,99,100).instance
		t.check(first.potency == 15 and first.duration_ticks == 360,"first application respects authored caps")

func _credit(t) -> void:
	var sim := preload("res://tests/combat_mechanics_test.gd").new()._fight(t,[],2)
	var original := sim.state.units[0]
	var victim := sim.state.units[1]
	var other := sim.state.units[2]
	var owner_kill := ReactionState.new(_rule(Hook.KILL))
	var other_kill := ReactionState.new(_rule(Hook.KILL))
	original.passive_states.append(owner_kill)
	other.passive_states.append(other_kill)
	var data := F.Burn.duplicate() as StatusDefinition
	data.stacking = Policy.ADD_POTENCY
	var stack := victim.apply_status(data,original.id,6).instance
	stack.elapsed = 59
	victim.health = 10
	EffectContext.new(0,other,victim,null,sim.events).apply_status(data,5,3)
	sim.step()
	t.check(victim.health == 0 and owner_kill.activations == 1 and other_kill.activations == 0,"merged periodic kill belongs to original caster")

func _rotate(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var holder := sim.state.units[1]
	var ctx := EffectContext.new(0,sim.state.units[0],holder,null,sim.events)
	var poison := F.Poison.duplicate() as StatusDefinition
	poison.at_limit = StatusDefinition.AtLimit.REFRESH_OLDEST
	t.check(not poison.validate().is_empty(),"rotation requires a stack limit")
	poison.max_stacks = 3
	var on_loss := _rule(Hook.DAMAGE_TAKEN)
	poison.reactions = [on_loss]
	var a := holder.apply_status(poison,1,10,5).instance
	var b := holder.apply_status(poison,1,15,2).instance
	var c := holder.apply_status(poison,1,8,4).instance
	a.elapsed = 15
	var old := holder.ordered_statuses()
	var listeners := holder.status_index.listeners(Hook.DAMAGE_TAKEN)
	var refreshed := ctx.apply_status(poison,12,6)
	t.check(refreshed.refreshed and refreshed.instance == a and a.elapsed == 0 and a.source_id == 0 and a.potency == 12 and a.remaining == 360,"oldest receives incoming properties")
	t.check(old == [a,b,c] and holder.ordered_statuses() == [b,c,a],"rotation preserves in-flight iteration")
	t.check(listeners == [a,b,c] and holder.status_index.listeners(Hook.DAMAGE_TAKEN) == [b,c,a],"listener snapshot stable across rotation")
	var snapshots := []
	var restored: Array[StatusInstance] = []
	for stack in holder.statuses:
		var saved := stack.snapshot("hero")
		snapshots.append(saved)
		restored.append(StatusInstance.from_snapshot(saved,poison,stack.source_id))
	var catalog := ContentCatalog.new()
	catalog.statuses = [poison]
	t.check(BattleState.valid_statuses({"hero":snapshots},catalog,["hero"]),"rotated order survives validation")
	holder.restore_statuses(restored)
	t.check(ctx.apply_status(poison,1,2).instance == restored[0],"next rotation survives reload")
	F.stacks(poison,3,7,3).resolve(ctx)
	t.check(holder.statuses.all(func(s): return s.potency == 7) and holder.statuses.size() == 3,"three applications rotate across three stacks")
	var before := holder.statuses.duplicate()
	t.check(not holder.apply_status(poison,1,1,1,true).applied,"a required slot cannot rotate an independent stack")
	var op := AilmentOperationEffect.new()
	op.ailment = poison
	op.operation = AilmentOperationEffect.Operation.DUPLICATE
	op.count = 1
	op.resolve(ctx)
	holder.apply_status(F.Bleed,0)
	op.operation = AilmentOperationEffect.Operation.CONVERT
	op.ailment = F.Bleed
	op.destination = F.stacks(poison,1,8,3)
	op.resolve(ctx)
	t.check(holder.has_status(F.Bleed.id) and before == holder.statuses.slice(0,3),"full conversion and duplication leave order and source intact")
	holder.remove_status(F.Bleed.id)
	ctx.cleanse(1)
	t.check(not holder.status_index.contains(before[2]),"cleanse removes newest rotated instance")

	holder.apply_status(poison,0)
	for i in BattleContext.MAX_STACKS_PER_TICK: holder.battle.reserve_stack()
	t.check(not holder.apply_status(poison,0).applied,"rotation cannot bypass the tick budget")

func _indexes(t) -> void:
	var sim: BattleSimulation = t.duel(Basic)
	var unit := sim.state.units[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 725
	var armor := unit.stats.get_value(Stat.ARMOR)
	var revision := unit.stats.revision
	unit.apply_status(F.Poison,1)
	t.check(unit.stats.revision > revision and unit.stats._cache.get(Stat.ARMOR) == armor,"icon revision advances without evicting armor")
	var options := [F.Bleed,F.Poison,F.Freeze]
	for i in 100:
		if i % 23 == 0: unit.restore_statuses(unit.statuses.duplicate())
		elif i % 17 == 0: unit.clear_temporary()
		elif i % 4 == 0 and unit.statuses: unit.remove_instance(unit.statuses[rng.randi_range(0,unit.statuses.size()-1)])
		else: unit.apply_status(options[rng.randi_range(0,2)],1,1,rng.randi_range(1,9))
		var expected := unit.statuses.duplicate()
		expected.sort_custom(StatusInstance.before)
		var ids := {}
		for stack in expected: ids[stack.definition.id] = true
		var valid := unit.ordered_statuses() == expected and unit.status_index.ailments == ids.size() and unit.status_index.independent == expected.size()
		for data in options:
			var matches := unit.statuses.filter(func(s): return s.definition.id == data.id)
			var shortest := 0
			var longest := 0
			for item in matches:
				if not shortest or item.remaining < shortest: shortest = item.remaining
				longest = maxi(longest,item.remaining)
			valid = valid and unit.status_index.duration(data.id,true) == shortest and unit.status_index.duration(data.id,false) == longest
			valid = valid and unit.status_index.matching(data.id) == matches and unit.status_index.count(data.id) == matches.size()
		t.check(valid,"cached vs scanned status queries at step %d" % i)
