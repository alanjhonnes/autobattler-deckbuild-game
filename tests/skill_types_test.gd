extends RefCounted

const Base = preload("res://tests/combat_mechanics_test.gd")
const Flash = preload("res://app/dev/examples/last_light.tres")
const Edge = preload("res://app/dev/examples/honed_edge.tres")
const Shot = preload("res://content/skills/blinding_shot.tres")
const Sigil = preload("res://app/dev/examples/focused_casting.tres")

func run(t) -> bool:
	for file in DirAccess.get_files_at("res://content/skills"):
		if file.ends_with(".tres"):
			var data: SkillDefinition = load("res://content/skills/" + file)
			t.check(data.validate().is_empty(),file + str(data.validate()))
	var skill := Edge.private_copy()
	skill.type_flags = 0
	t.check(&"spell" not in skill.gameplay_tags(),"untyped cast")
	skill.type_flags = SkillTypeRegistry.bit(&"imbuement")
	var types := skill.gameplay_tags()
	t.check(GameplayTag.matches(types,[&"spell",&"enhancement"],[],[&"enhancement",&"spell"]),"hybrid matches both parents")
	t.check(skill.validate().is_empty(),"imbuement valid")
	skill.type_flags = SkillTypeRegistry.bit(&"signet")
	t.check(not skill.validate().is_empty(),"paid signet rejected")
	skill = Flash.private_copy()
	skill.targets_ally = false
	t.check(not skill.validate().is_empty(),"hostile flash rejected")
	var sim := Base.new()._fight(t,[Shot,Flash,Edge,Sigil])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var grant := Sigil.effects[0].status.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as EmpowermentDefinition
	grant.required_tags = [&"spell"]
	grant.any_tags = [&"spell",&"enchantment"]
	hero.apply_status(grant,0)
	t.check(sim.start(hero,hero.loadout.slots[0],foe),"start fixed-time Attack")
	var pending := hero.action
	var cost := hero.energy
	t.check(sim.start(hero,hero.loadout.slots[1],hero),"flash during shot")
	t.check(hero.action == pending and hero.energy == cost - 2,"discount once, preserve action")
	var stack: StatusInstance = hero.in_category(StatusDefinition.Category.BUFF)[0]
	t.check(&"spell" in stack.source_types and &"spell" not in stack.carried_types and &"enchantment" in stack.carried_types,"status type projection")
	var observer := TriggeredReaction.new()
	observer.trigger = CombatReaction.Hook.STATUS_ENDED
	observer.side = TriggeredReaction.Side.TARGET
	observer.tag_subject = TriggeredReaction.TagSubject.STATUS
	observer.required_tags = [&"enchantment"]
	var removal := EffectContext.new(0,foe,hero,Shot,sim.events)
	t.check(observer.accepts(removal,hero,null,stack),"observer sees the departing status")
	observer.required_tags = [&"spell"]
	t.check(not observer.accepts(removal,hero,null,stack),"status excludes Spell")
	observer.tag_subject = TriggeredReaction.TagSubject.SOURCE_SKILL
	t.check(observer.accepts(removal,hero,null,stack),"observer sees source independent of remover")
	var saved := StatusInstance.from_snapshot(JSON.parse_string(JSON.stringify(stack.snapshot("hero"))),stack.definition,-1)
	t.check(saved.carried_types == stack.carried_types and saved.source_types == stack.source_types,"types survive missing caster")
	var ctx := EffectContext.new(0,hero,hero,Flash,sim.events)
	var guard := GuardEffect.new()
	guard.override_types = true
	guard.resolve(ctx)
	hero.health = 100
	var dispel := CleanseEffect.new()
	dispel.category = StatusDefinition.Category.BUFF
	dispel.required_types = [&"enchantment"]
	dispel.resolve(ctx)
	t.check(hero.health == 108 and not dispel.can_target(hero) and hero.in_category(dispel.category).size() == 1,"selective dispel triggers heal once")
	Edge.effects[0].resolve(EffectContext.new(0,hero,hero,Edge,sim.events))
	sim.advance(0.6)
	t.check(hero.adrenaline == 1 and foe.health == 132,"fixed-time Attack grants adrenaline and one extra hit payout")
	var blocked := Base.new()._fight(t,[Shot])
	var block := StatusDefinition.flag(&"block")
	block.modifiers[CombatStat.Type.ATTACK_BLOCK_CHANCE] = 1
	blocked.state.units[1].apply_status(block,1)
	Base.new()._use(blocked,0)
	blocked.advance(0.6)
	t.check(blocked.state.units[1].health == 150 and blocked.state.units[0].adrenaline == 0,"fixed-time Attack can be blocked")
	return true
