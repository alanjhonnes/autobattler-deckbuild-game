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

func run(t) -> bool:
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
