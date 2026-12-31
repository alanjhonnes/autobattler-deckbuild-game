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
	_regressions(t)
	_weapon_and_sigil_tests(t)
	return true

func _weapon_and_sigil_tests(t) -> void:
	var catalog := preload("res://content/catalog.tres")
	t.check(catalog.validate().is_empty(),str(catalog.validate()))
	var skills := {}
	for rule in catalog.collectibles:
		skills[rule.skill.id] = rule.skill
	var sim := Base.new()._fight(t,[skills.sharpen_blade,skills.flame_weapon,skills.apply_poison,skills.radiant_weapon,Shot])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	for i in 4:
		var skill: SkillDefinition = hero.loadout.slots[i].definition
		skill.effects[0].resolve(EffectContext.new(0,hero,hero,skill,sim.events))
		if i == 1: t.check(hero.statuses.size() == 2,"physical and magical weapons coexist")
	t.check(hero.statuses.size() == 2 and hero.has_status(&"apply_poison") and hero.has_status(&"radiant_weapon"),"replace only the matching slot")
	hero.health = 100
	sim.start(hero,hero.loadout.slots[4],foe)
	sim.advance(0.6)
	t.check(hero.health == 104 and foe.status_index.first(&"Poison").potency == 3,"both weapon riders fire")
	sim = Base.new()._fight(t,[skills.sigil_of_amplification,skills.sigil_of_celerity,skills.sigil_of_torment,skills.withering_hex])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	for i in 3: t.check(sim.start(hero,hero.loadout.slots[i],hero),"stack Sigil")
	var spell := hero.loadout.slots[3]
	var q := ActionRules.preview(hero,spell)
	t.check(q.modifiers.matches.size() == 3 and is_equal_approx(q.duration,0.7/1.5),"three Sigils apply to the same Curse Spell")
	t.check(sim.start(hero,spell,foe),"commit empowered Curse")
	sim.advance(0.6)
	t.check(hero.statuses.size() == 1 and hero.has_status(&"sigil_of_celerity"),"one Celerity charge left")
	var curses := foe.in_category(StatusDefinition.Category.CURSE)
	t.check(curses.size() == 1 and curses[0].duration_ticks == BattleState.ticks(8.75),"Torment extends Curse")
	t.check(curses[0].potency == 8,"Amplification boosts periodic damage")
	sim = Base.new()._fight(t,[skills.signet_of_mercy,skills.signet_of_vigor,skills.signet_of_retribution,skills.signet_of_the_hunt])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	hero.health = 20
	for i in 4:
		t.check(sim.start(hero,hero.loadout.slots[i],hero if i < 2 else foe),"free Signet")
		sim.advance(1.6)
	t.check(hero.health == 115 and hero.adrenaline == 1,"Mercy doubles below threshold and Vigor counts enemies")
	t.check(foe.health == 115 and foe.in_category(StatusDefinition.Category.AILMENT).size() == 3,"Retribution counts injuries and Hunt applies three Marks")
	sim = Base.new()._fight(t,[skills.hold_the_line,skills.fear_no_evil,skills.aim_for_the_eyes,Shot])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	hero.adrenaline = 2
	var armor := hero.stats.get_value(CombatStat.Type.ARMOR)
	for i in 3: t.check(sim.start(hero,hero.loadout.slots[i],hero),"shout without a Curse")
	t.check(hero.stats.get_value(CombatStat.Type.ARMOR) == armor + 30,"armor from both shouts")
	foe.apply_status(preload("res://content/statuses/blind.tres"),0)
	sim.start(hero,hero.loadout.slots[3],foe)
	sim.advance(0.6)
	t.check(foe.health == 138,"Aim increases attack skill damage against Blind")
	sim = Base.new()._fight(t,[skills.signet_of_disruption])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	hero.energy = 0
	sim.start(foe,foe.loadout.slots[0],hero)
	sim.start(hero,hero.loadout.slots[0],foe)
	sim.advance(0.3)
	t.check(hero.energy == 5 and foe.action == null,"Disruption refunds caster on successful interrupt")
	sim = Base.new()._fight(t,[skills.sigil_of_compassion,skills.heal])
	hero = sim.state.units[0]
	hero.health = 50
	sim.start(hero,hero.loadout.slots[0],hero)
	sim.start(hero,hero.loadout.slots[1],hero)
	sim.advance(0.7)
	t.check(hero.energy == 41 and hero.health == 95,"Compassion boosts healing and lowers energy cost")
	for id in [&"flame_weapon",&"consecrated_weapon",&"vampiric_weapon"]:
		sim = Base.new()._fight(t,[skills[id],Shot])
		hero = sim.state.units[0]
		foe = sim.state.units[1]
		hero.health = 100
		sim.start(hero,hero.loadout.slots[0],hero)
		sim.advance(1.6)
		sim.start(hero,hero.loadout.slots[1],foe)
		sim.advance(0.6)
		match id:
			&"flame_weapon":
				var ailments := foe.in_category(StatusDefinition.Category.AILMENT)
				t.check(ailments.size() == 2 and ailments[1].potency == 4 and ailments[1].carried_types.is_empty(),"Flame Weapon adds independent Burn")
			&"consecrated_weapon":
				t.check(hero.health == 102 and foe.health == 134,"Consecrated Weapon deals damage and heals")
			&"vampiric_weapon":
				t.check(hero.health == 105 and foe.health == 135,"Vampiric Weapon steals HP")

func _regressions(t) -> void:
	var rules := {}
	for rule in preload("res://content/catalog.tres").collectibles:
		rules[rule.skill.id] = rule
	for key in [&"radiant_weapon",&"consecrated_weapon"]:
		var weapon: SkillDefinition = rules[key].skill
		var battle := Base.new()._fight(t,[rules.sigil_of_compassion.skill,weapon,Shot],2)
		var unit := battle.state.units[0]
		var victim := battle.state.units[1]
		unit.health = 80
		victim.health = 10
		battle.start(unit,unit.loadout.slots[0],unit)
		var preview := ActionRules.preview(unit,unit.loadout.slots[1])
		t.check(preview.energy == weapon.energy_cost and preview.modifiers.matches.is_empty(),"delayed healing cannot consume Compassion")
		battle.start(unit,unit.loadout.slots[1],unit)
		battle.advance(1.6)
		battle.start(unit,unit.loadout.slots[2],victim)
		battle.advance(0.6)
		t.check(victim.health == 0 and unit.health == (84 if key == &"radiant_weapon" else 82),"killing hit heals via " + String(key))
		t.check(unit.has_status(&"sigil_of_compassion"),"unused Compassion remains")
	var sim := Base.new()._fight(t,[rules.signet_of_disruption.skill,rules.aim_for_the_eyes.skill,rules.fear_no_evil.skill])
	var hero := sim.state.units[0]
	var foe := sim.state.units[1]
	var slots := hero.loadout.slots
	var interrupt: SkillRule = rules.signet_of_disruption
	foe.action = ActiveAction.new(SkillSlotState.new(rules.fireball.skill),0,0,0.25)
	for due in [10,15,16]:
		foe.action.due = due
		t.check(interrupt.matches(hero,foe,sim.state,slots[0]) == (due > 15),"interrupt deadline " + str(due))
	var haste := StatusDefinition.flag(&"haste")
	haste.modifiers[CombatStat.Type.CAST_SPEED] = 0.5
	var fast := hero.apply_status(haste,0).instance
	foe.action.due = 14
	t.check(interrupt.matches(hero,foe,sim.state,slots[0]),"cast haste enables a close interrupt")
	hero.remove_instance(fast)
	foe.action.due = 16
	hero.apply_status(preload("res://content/statuses/freeze.tres"),1)
	t.check(not interrupt.matches(hero,foe,sim.state,slots[0]),"Freeze delays the interrupt")
	t.check(not rules.aim_for_the_eyes.matches(hero,hero,sim.state),"no Blind, save shout")
	foe.apply_status(preload("res://content/statuses/blind.tres"),0)
	t.check(rules.aim_for_the_eyes.matches(hero,hero,sim.state),"Blind enables shout")
	t.check(not rules.fear_no_evil.matches(hero,hero,sim.state),"save cleanse")
	hero.health = 80
	foe.hostile = hero.hostile
	foe.health = 80
	t.check(rules.fear_no_evil.matches(hero,hero,sim.state),"two injured allies enable defensive shout")
	foe.hostile = not hero.hostile
	hero.apply_status(preload("res://content/statuses/withering_hex.tres"),1)
	t.check(rules.fear_no_evil.matches(hero,hero,sim.state),"Curse enables shout")
	sim = Base.new()._fight(t,[rules.sigil_of_compassion.skill,rules.heal.skill])
	hero = sim.state.units[0]
	hero.definition.priorities[0] = rules.sigil_of_compassion
	hero.definition.priorities[1] = rules.heal.duplicate()
	var ai := PriorityAI.new()
	var setup := hero.loadout.slots[0]
	var heal := hero.loadout.slots[1]
	t.check(ai.choose(hero,sim.state).slot != setup,"no injured target")
	hero.health = 50
	hero.energy = 9
	t.check(ai.choose(hero,sim.state).slot == setup,"enough for discount plus Sigil")
	hero.energy = 8
	t.check(ai.choose(hero,sim.state).slot != setup,"reserve cost of both skills")
	hero.energy = 50
	heal.remaining = 800
	t.check(ai.choose(hero,sim.state).slot != setup,"no eligible spell ready")
	heal.remaining = 0
	hero.definition.priorities[1].manual_only = true
	t.check(ai.choose(hero,sim.state).slot != setup,"ignore reserved spells")
	var first := StatusDefinition.flag(&"one")
	first.exclusive_group = &"test"
	var second := StatusDefinition.flag(&"two")
	second.exclusive_group = first.exclusive_group
	var old := hero.apply_status(first,0).instance
	var active := hero.apply_status(second,0).instance
	t.check(old.end_reason == StatusInstance.EndReason.REPLACED and hero.status_index.exclusive(&"test") == active,"custom group replacement")
	hero.remove_instance(active)
	t.check(not hero.status_index.exclusive(&"test"),"group released on removal")
