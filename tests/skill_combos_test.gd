extends RefCounted

const Catalog = preload("res://content/catalog.tres")
const Basic = preload("res://content/skills/basic_attack.tres")
const IDS := "final_thrust bloodlust on_my_mark serrated_edge unbreakable pinning_shot spread_out barbed_arrows signet_of_venom reversal_of_fortune signet_of_purity last_prayer renewing_light judgment stand_together signet_of_conviction shatter combustion frost_weapon arcane_discharge seal_of_winter spiteful_spirit doom devour_hexes signet_of_corruption"
var sim: BattleSimulation
var hero: CombatantState
var ally: CombatantState
var foe: CombatantState
var other: CombatantState
var ai := PriorityAI.new()

func _unit() -> CombatantDefinition:
	var unit := CombatantDefinition.new()
	unit.basic_attack = Basic
	unit.regeneration = 0
	return unit

func _setup(t, rule: SkillRule) -> void:
	var encounter := EncounterDefinition.new()
	var actor := _unit()
	actor.priorities = [rule]
	encounter.party = [actor,_unit()]
	encounter.enemies = [_unit(),_unit()]
	sim = BattleSimulation.new(encounter,t.Passive.new())
	hero = sim.state.units[0]
	ally = sim.state.units[1]
	foe = sim.state.units[2]
	other = sim.state.units[3]

func _add(unit: CombatantState, key: String, count := 1, potency := 0, seconds := -1.0) -> void:
	var data: StatusDefinition = load("res://content/statuses/"+key+".tres")
	for i in count: unit.apply_status(data,hero.id,potency,seconds)

func _grant(unit: CombatantState, key: String) -> void:
	var skill: SkillDefinition = load("res://content/skills/"+key+".tres")
	var ctx := EffectContext.new(0,hero,unit,skill,sim.events)
	for effect in skill.effects: effect.resolve(ctx)

func _basic(unit: CombatantState, victim: CombatantState) -> void:
	var ctx := EffectContext.new(0,unit,victim,Basic,sim.events)
	for effect in Basic.effects: effect.resolve(ctx)

func _chosen() -> bool:
	var choice := ai.choose(hero,sim.state)
	return choice != null and choice.slot == hero.loadout.slots[0]

func _condition_edges(t) -> void:
	_setup(t,preload("res://content/ai/apply_bandage.tres"))
	hero.health = 105
	ally.health = 1
	t.check(not _chosen(),"strict self HP ignores injured allies and excludes exactly 70%")
	hero.health -= 1
	t.check(_chosen(),"strict self HP below threshold")
	_setup(t,preload("res://content/ai/heal.tres"))
	ally.health = 135
	t.check(_chosen() and ai.choose(hero,sim.state).target == ally,"inclusive target HP accepts exactly 90%")
	ally.health += 1
	t.check(not _chosen(),"inclusive target HP excludes higher ratios")
	_setup(t,preload("res://content/ai/flurry.tres"))
	t.check(_chosen(),"stance available without a posture")
	_add(hero,"bloodlust")
	t.check(not _chosen(),"different stance blocks automatic replacement")
	_setup(t,preload("res://content/ai/aim_for_the_eyes.tres"))
	_add(ally,"blind")
	t.check(not _chosen(),"friendly Blind does not qualify")
	_add(other,"blind")
	t.check(_chosen(),"any living Blind enemy qualifies")
	other.health = 0
	t.check(not _chosen(),"defeated enemy excluded")
	_setup(t,preload("res://content/ai/fear_no_evil.tres"))
	hero.health = 90
	t.check(not _chosen(),"one injured ally is insufficient")
	ally.health = 90
	t.check(_chosen(),"two allies at exactly 60% qualify")
	ally.health = 150
	_add(ally,"doom")
	t.check(_chosen(),"one Curse qualifies without two injured allies")
	_setup(t,preload("res://content/ai/doom.tres"))
	_add(foe,"doom")
	t.check(ai.choose(hero,sim.state).target == other,"avoid an existing Curse")
	_add(other,"doom")
	t.check(not _chosen(),"skip when all targets are already cursed")

func _heal_edges(t) -> void:
	_setup(t,preload("res://content/ai/last_prayer.tres"))
	for key in ["last_prayer","consecrated_weapon"]:
		var skill: SkillDefinition = load("res://content/skills/"+key+".tres")
		var tags := skill.gameplay_tags()
		t.check(&"delayed_healing" in tags and &"healing" not in tags,key+" remains a delayed heal")
		var data: StatusDefinition = load("res://content/statuses/"+key+".tres")
		var payload := data.reactions.back().effects[0] as SkillEffect
		var ctx := EffectContext.new(0,ally,ally,skill,sim.events)
		hero.health = 150
		ally.health = 150
		var before := sim.events.size()
		payload.resolve(ctx)
		t.check(sim.events.size() == before,key+" no empty heal event")
		hero.health = 90
		ally.health = 90
		payload.resolve(ctx)
		t.check(hero.health == 90 and ally.health > 90,key+" later caster wins equal HP ratios")
		hero.health = 50
		payload.resolve(ctx)
		t.check(hero.health > 50,key+" lower HP beats caster preference")

func _redundant_checks(t) -> void:
	_setup(t,preload("res://content/ai/stand_together.tres"))
	var slot := hero.loadout.slots[0]
	t.check(not ActionRules.allowed(hero,slot,hero) and not _chosen(),"required branch gates manual and automatic use")
	_grant(ally,"renewing_light")
	t.check(ActionRules.allowed(hero,slot,hero) and _chosen(),"eligible non-caster makes branch available")
	ally.health = 0
	t.check(not _chosen(),"dead secondary recipients do not qualify")
	for key in ["barbed_arrows","serrated_edge","bloodlust","frost_weapon"]:
		_setup(t,preload("res://content/ai/mark.tres"))
		hero.health = 75
		_add(foe,"bleed",1,6)
		_grant(hero,key)
		_grant(foe,"reversal_of_fortune")
		_basic(hero,foe)
		t.check(not foe.has_status(&"reversal_of_fortune") and hero.health == 75 and foe.statuses.size() == 1,key+" blocked Attack skips after-hit effects")

func _inspection(t) -> void:
	var panel := preload("res://app/dev/inspection_policy.gd").new()
	_setup(t,preload("res://content/ai/pinning_shot.tres"))
	_add(foe,"mark",1,0,1.6)
	var snapshot := panel.preview(hero,sim.state)
	t.check(not _chosen() and snapshot.rows[0].eligible.is_empty() and snapshot.rows[0].note != "Lower priority","inspector excludes Mark expiring on impact")
	_add(foe,"mark")
	snapshot = panel.preview(hero,sim.state)
	t.check(_chosen() and snapshot.pick == 0 and snapshot.rows[0].eligible == [foe.id],"inspector and AI agree on a lasting Mark")

func _equip(unit: CombatantState, key: String) -> SkillSlotState:
	var slot := SkillSlotState.new(load("res://content/skills/"+key+".tres"))
	slot.binding_id = key
	unit.loadout.slots.insert(unit.loadout.slots.size()-1,slot)
	return slot

func _discipline(t) -> void:
	_setup(t,preload("res://content/ai/signet_of_discipline.tres"))
	var first := _equip(hero,"flurry")
	var second := _equip(hero,"bloodlust")
	var attack := _equip(hero,"pinning_shot")
	attack.start_cooldown(10)
	first.start_cooldown(6)
	t.check(not _chosen(),"ignore non-Stances and account for signet cast time")
	var speed := StatusDefinition.flag(&"speed")
	speed.modifiers[CombatStat.Type.RECHARGE_RATE] = 1.0
	hero.apply_status(speed,0,0,0.25)
	first.start_cooldown(6.75)
	t.check(_chosen(),"AI accounts for expiring recharge bonus while casting")
	hero.remove_status(speed.id)
	first.start_cooldown(8)
	second.start_cooldown(2)
	t.check(_chosen() and sim.start(hero,hero.loadout.slots[0],hero),"automatic Discipline")
	sim.advance(0.5)
	t.check(first.remaining == 90 and second.is_ready() and attack.remaining == 570,"advance all Stances only and clamp at zero")
	var effect := AdvanceCooldownsEffect.new()
	effect.seconds = 0
	effect.percent = 50
	effect.longest_only = true
	var ctx := EffectContext.new(0,hero,hero,null,sim.events)
	effect.excluded_tags = [&"signet"]
	effect.resolve(ctx)
	t.check(attack.remaining == 285 and first.remaining == 90,"percentage reduction of longest eligible timer")
	effect.increase = true
	effect.resolve(ctx)
	t.check(attack.work_remaining == 427.5,"percentage increase preserves fractional work")

func _focus(t) -> void:
	_setup(t,preload("res://content/ai/predators_focus.tres"))
	var attack := _equip(hero,"pinning_shot")
	t.check(not _chosen(),"Focus waits for Marks")
	_add(foe,"mark",4)
	t.check(_chosen() and sim.start(hero,hero.loadout.slots[0],hero),"automatic Focus")
	var action := ActiveAction.new(attack,foe.id,0,1)
	action.tags = attack.tags()
	var ctx := EffectContext.new(0,hero,foe,attack.definition,sim.events,action)
	t.check(ctx.hit(20,0,&"").base == 29,"Focus caps at three Marks")
	_add(other,"mark")
	ctx = EffectContext.new(0,hero,other,attack.definition,sim.events,action)
	t.check(ctx.hit(20,0,&"").base == 23,"Focus recalculates per target")
	action.tags = hero.loadout.slots.back().tags()
	t.check(ctx.hit(20,0,&"").base == 20,"basic attacks excluded from Focus")

func _counters(t) -> void:
	_setup(t,preload("res://content/ai/hunting_instinct.tres"))
	other.health = 0
	t.check(not _chosen(),"save Hunting Instinct for multiple enemies")
	other.health = 150
	t.check(_chosen() and sim.start(hero,hero.loadout.slots[0],hero),"automatic Hunting Instinct")
	_grant(foe,"reversal_of_fortune")
	_basic(hero,foe)
	t.check(not foe.has_status(&"Mark"),"block does not spend the first hit")
	_basic(hero,foe)
	_basic(hero,foe)
	_basic(hero,other)
	t.check(foe.status_index.count(&"Mark") == 2 and other.status_index.count(&"Mark") == 2,"once per enemy")
	var hunt := hero.statuses[0]
	var local := StatusInstance.from_snapshot(hunt.snapshot(""),hunt.definition,0)
	t.check(local.triggers[0].counts.size() == 2 and hunt.snapshot("",true).triggers.trigger_0.size() == 2,"in-fight copy keeps targets, new encounter drops enemy slots")
	_setup(t,preload("res://content/ai/weapon_of_justice.tres"))
	_grant(hero,"flame_weapon")
	var choice := ai.choose(hero,sim.state)
	t.check(choice.target == ally and sim.start(hero,choice.slot,ally),"Justice uses an open Imbuement slot")
	sim.advance(1.5)
	_grant(foe,"reversal_of_fortune")
	_basic(ally,foe)
	_basic(ally,foe)
	_basic(ally,other)
	t.check(not other.has_status(&"Blind"),"blocked hit does not advance Justice")
	hero.definition.instance_id = &"hero"
	ally.definition.instance_id = &"ally"
	var saved := {}
	sim.state.save_statuses(saved)
	saved = JSON.parse_string(JSON.stringify(saved))
	t.check(BattleState.valid_statuses(saved,Catalog,["hero","ally"]),"partial hit counter passes checkpoint validation")
	sim.state.restore_statuses(saved,Catalog)
	_basic(ally,foe)
	t.check(foe.status_index.count(&"Blind") == 1,"third landed hit after restore blinds")
	for i in 3: _basic(ally,other)
	t.check(other.status_index.count(&"Blind") == 1,"counter repeats on sixth hit")
	for i in 2: _basic(ally,other)
	foe.health = 1
	_basic(ally,foe)
	var lethal_save := {}
	sim.state.save_statuses(lethal_save)
	t.check(BattleState.valid_statuses(lethal_save,Catalog,["hero","ally"]),"lethal third hit leaves valid progress")
	saved.ally[0].triggers.trigger_0[2].global = 3
	t.check(not BattleState.valid_statuses(saved,Catalog,["hero","ally"]),"reject progress inconsistent with activations")

func _trigger_scopes(t) -> void:
	_setup(t,preload("res://content/ai/weapon_of_justice.tres"))
	var rule := TriggeredReaction.new()
	rule.key = &"progress"
	rule.every = 2
	rule.scope = TriggeredReaction.Scope.SOURCE
	var counter := ReactionState.new(rule)
	var a := EffectContext.new(0,foe,hero,Basic,sim.events)
	var b := EffectContext.new(0,other,hero,Basic,sim.events)
	t.check(not counter.qualifies(a) and not counter.qualifies(b) and counter.qualifies(a),"separate source counters")
	rule.scope = TriggeredReaction.Scope.SKILL
	counter = ReactionState.new(rule)
	a.action = ActiveAction.new(hero.loadout.slots[0],foe.id,0,1)
	b.action = ActiveAction.new(hero.loadout.slots.back(),foe.id,0,1)
	t.check(not counter.qualifies(a) and not counter.qualifies(b) and counter.qualifies(b),"separate skill counters")
	var data := StatusDefinition.flag(&"test_progress")
	data.reactions = [rule]
	var instance := StatusInstance.new(data,0,0,5,1)
	instance.triggers[0].qualifies(a)
	rule.preserve_on_refresh = true
	instance.reset_triggers(true)
	t.check(instance.triggers[0].qualifies(a),"refresh can preserve partial progress")
	rule.preserve_on_refresh = false
	instance.reset_triggers(true)
	t.check(instance.triggers[0].counts.is_empty(),"refresh clears counters by default")

func _modifier_sources(t) -> void:
	_setup(t,preload("res://content/ai/weapon_of_justice.tres"))
	var power := StatusDefinition.flag(&"power")
	power.modifiers[CombatStat.Type.HEALING_DEALT] = 0.5
	power.modifiers[CombatStat.Type.PERIODIC_DAMAGE_DEALT] = 1.0
	hero.apply_status(power,hero.id)
	ally.health = 50
	EffectContext.new(0,hero,ally,null,sim.events).heal(20)
	t.check(ally.health == 80,"healing dealt uses healer stats")
	var bleed := preload("res://content/statuses/bleed.tres")
	foe.apply_status(bleed,ally.id,5)
	foe.apply_status(bleed,hero.id,5)
	sim.advance(1)
	t.check(foe.health == 135,"grouped periodic damage scales each source independently")

func _despair(t) -> void:
	_setup(t,preload("res://content/ai/seal_of_despair.tres"))
	other.health = 0
	t.check(not _chosen(),"save Seal against a lone non-healer")
	_equip(foe,"heal")
	t.check(_chosen(),"Seal recognizes a lone healer")
	other.health = 150
	t.check(sim.start(hero,hero.loadout.slots[0],foe),"cast Seal")
	sim.advance(2)
	foe.health = 60
	var ctx := EffectContext.new(0,hero,foe,null,sim.events)
	ctx.heal(40)
	t.check(foe.health == 80,"Seal halves incoming healing")
	ctx = EffectContext.new(0,other,hero,null,sim.events)
	t.check(ctx.hit(40,0,&"").base == 34,"Seal reduces direct hits on every enemy")
	ctx.indirect_damage(10)
	t.check(hero.health == 106,"Seal leaves indirect damage intact")
	sim.advance(8)
	t.check(ctx.hit(40,0,&"").base == 40,"outgoing damage restored on expiry")

func run(t) -> bool:
	_discipline(t)
	_focus(t)
	_counters(t)
	_despair(t)
	_modifier_sources(t)
	_trigger_scopes(t)
	_condition_edges(t)
	_heal_edges(t)
	_inspection(t)
	_redundant_checks(t)
	for key in IDS.split(" "):
		var rule: SkillRule = load("res://content/ai/"+key+".tres")
		t.check(rule in Catalog.reserve and rule in Catalog.collectibles and rule.skill in Catalog.skills,key+" available in practice and collection")
		t.check(not rule.skill.all_scalings().is_empty() and rule.skill.prepared({rule.skill.profession.attributes[0]:20}).validate().is_empty(),key+" rank scaling")
		_setup(t,rule)
		_prepare(t,key)
		var choice := ai.choose(hero,sim.state)
		t.check(_chosen(),key+" automatic trigger")
		if not _chosen(): continue
		t.check(sim.start(hero,choice.slot,choice.target),key+" AI order commits")
		if hero.action: sim.advance(float(hero.action.due)/BattleState.HZ)
		_check(t,key)
	return true

func _prepare(t,key: String) -> void:
	if key not in ["on_my_mark","barbed_arrows","frost_weapon","seal_of_winter","spiteful_spirit","doom"]:
		t.check(not _chosen(),key+" waits without setup")
	match key:
		"final_thrust":
			_add(hero,"bloodlust",1,0,6)
			t.check(not _chosen(),"save a fresh stance")
			hero.statuses[0].remaining = BattleState.ticks(1.6)
			t.check(not _chosen(),"stance expiring on the strike tick cannot pay")
			hero.statuses[0].remaining = BattleState.ticks(2)
		"bloodlust","serrated_edge":
			hero.health = 100
			_add(foe,"bleed",1,6)
		"unbreakable","arcane_discharge": hero.health = 80
		"pinning_shot":
			_add(foe,"mark",1,0,1.8)
			t.check(_chosen(),"normal weapon reaches Mark")
			_add(hero,"freeze")
			t.check(not _chosen(),"slower attack cannot reach the same Mark")
			_add(foe,"mark")
		"spread_out","last_prayer","renewing_light": ally.health = 80
		"signet_of_venom":
			_add(foe,"poison",2,3)
			t.check(not _chosen(),"wait for third Poison stack")
			_add(foe,"poison",1,3)
		"reversal_of_fortune":
			t.check(sim.start(foe,foe.loadout.slots[0],ally),"incoming weapon hit")
		"signet_of_purity":
			ally.health = 80
			_add(ally,"blind",4)
		"judgment":
			_grant(hero,"last_prayer")
			t.check(not _chosen(),"wait for second Enchantment")
			_grant(hero,"renewing_light")
		"stand_together": _grant(ally,"renewing_light")
		"signet_of_conviction":
			hero.health = 60
			_grant(hero,"last_prayer")
			_grant(hero,"doom")
		"shatter":
			_add(foe,"freeze")
			t.check(not _chosen(),"preserve a single Freeze")
			_add(foe,"freeze",1,0,0.5)
			t.check(not _chosen(),"ignore Freeze that expires while casting")
			_add(foe,"freeze",4)
		"combustion":
			_add(foe,"burn",1,3)
			t.check(not _chosen(),"save weak Burn")
			_add(foe,"burn",1,14)
		"frost_weapon": _grant(hero,"radiant_weapon")
		"devour_hexes":
			hero.health = 80
			_grant(foe,"doom")
			t.check(not _chosen(),"save lone Curse")
			_grant(foe,"spiteful_spirit")
		"signet_of_corruption": _grant(foe,"doom")

func _check(t,key: String) -> void:
	match key:
		"final_thrust": t.check(hero.statuses.is_empty() and foe.health == 125,"spend stance for 320% weapon hit")
		"bloodlust":
			_basic(hero,foe)
			t.check(hero.health == 108,"Bleed enables healing")
		"on_my_mark": t.check(foe.status_index.count(&"Mark") == 2 and hero.adrenaline == 1 and ally.adrenaline == 1,"mark one and inspire all")
		"serrated_edge","barbed_arrows","frost_weapon":
			var unit := ally if key == "frost_weapon" else hero
			_basic(unit,foe)
			var id := &"Freeze" if unit == ally else &"Bleed"
			t.check(foe.status_index.count(id) == (2 if key == "serrated_edge" else 1),key+" weapon rider")
		"unbreakable":
			t.check(hero.stats.get_value(CombatStat.Type.ARMOR) == 40,"armor before attack")
			var slot := SkillSlotState.new(preload("res://content/skills/quick_strike.tres"))
			hero.loadout.slots.append(slot)
			hero.adrenaline = 3
			t.check(sim.start(hero,slot,foe),"strike after Unbreakable")
			sim.advance(3)
			t.check(not hero.has_status(&"unbreakable"),"Attack ends armor")
		"pinning_shot": t.check(foe.status_index.count(&"Freeze") == 2 and foe.has_status(&"Mark"),"exploit and preserve Mark")
		"spread_out": t.check(ally.stats.get_value(CombatStat.Type.ATTACK_BLOCK_CHANCE) == 0.25,"party weapon block")
		"signet_of_venom": t.check(foe.statuses[0].remaining == BattleState.ticks(7.5),"extend Poison by three seconds")
		"reversal_of_fortune":
			ally.health = 90
			sim.advance(1.2)
			t.check(ally.health == 120 and not ally.has_status(&"reversal_of_fortune"),"first hit blocked and healed")
			_basic(foe,ally)
			t.check(ally.health == 112,"second hit lands")
		"signet_of_purity": t.check(ally.health == 110 and ally.statuses.size() == 1,"heal per stack removed")
		"last_prayer":
			sim.advance(4)
			t.check(ally.health == 115,"delayed heal selects wounded ally")
		"renewing_light":
			ally.energy = 10
			sim.advance(8)
			t.check(ally.health == 144 and ally.energy == 15,"eight ticks then energy")
		"judgment": t.check(foe.health == 131,"two Enchantments add 80% weapon damage")
		"stand_together": t.check(ally.has_status(&"stand_together") and not hero.has_status(&"stand_together"),"only enchanted allies")
		"signet_of_conviction": t.check(hero.health == 100,"flash and enchantment count, Curse excluded")
		"shatter": t.check(foe.health == 40 and foe.statuses.size() == 1,"four Freeze cap on damage and removal")
		"combustion": t.check(foe.health == 99 and foe.statuses.is_empty(),"detonate pending Burn")
		"arcane_discharge":
			sim.set_focus(other.id)
			sim.advance(4)
			t.check(other.health == 125,"discharge at current focus")
		"seal_of_winter": t.check(foe.health == 105 and other.status_index.count(&"Freeze") == 3,"damage and freeze all enemies")
		"spiteful_spirit":
			sim.start(foe,foe.loadout.slots[0],hero)
			sim.advance(2)
			t.check(foe.health == 138,"punish completed basic attack")
		"doom":
			sim.advance(8)
			t.check(foe.health == 60,"Doom expires once")
		"devour_hexes": t.check(foe.health == 0 and hero.health == 100 and foe.statuses.is_empty(),"Doom triggers once during two-Curse payoff")
		"signet_of_corruption": t.check(foe.status_index.ailments == 3,"three different ailments on cursed target")
