extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://expedition/run.gd")
const Stat = CombatStat.Type

func run(t) -> bool:
	var setup := Setup.new(t.ENCOUNTER)
	for key in ["endure_pain","gladiators_defense","battle_rage","flurry"]:
		t.check(setup.equip("Warrior", key, 0), "equip " + key)
	for key in ["apply_bandage","monkeys_agility","tigers_reflexes"]:
		t.check(setup.equip("Ranger", key, 0), "equip " + key)
	setup.set_level(20)
	setup.builds.Ranger.ranks["Wilderness Survival"] = 10
	t.check(setup.equip_passive("Ranger","choice/stance_dancing/hero/Ranger"), "choose Stance Dancing")
	var sim := BattleSimulation.new(setup.snapshot(), t.Passive.new())
	var w := sim.state.units[0]
	var r := sim.state.units[1]
	var foe := sim.state.units[3]
	var slots := w.loadout.slots
	w.adrenaline = 4
	t.check(sim.start(w,slots[3],w) and w.adrenaline == 0, "pay for Endure Pain")
	var incoming := EffectContext.new(0,foe,w,foe.definition.basic_attack,sim.events)
	var hit := incoming.hit(60,0,&"")
	t.check(w.health == w.max_health - hit.amount + roundi(hit.amount * 0.3), "heal after armor")
	var hp := w.health
	incoming.indirect_damage(7)
	t.check(w.health == hp - 7, "no recovery from indirect damage")
	t.check(sim.start(w,slots[2],w), "enter Gladiator's Defense")
	var before := foe.health
	for i in 30:
		if incoming.hit(1,0,&"").chance_block: break
	t.check(foe.health == before - 15, "block retaliates once")
	t.check(sim.start(w,slots[0],w) and is_equal_approx(w.stats.get_value(Stat.WEAPON_DAMAGE),0.75) and is_equal_approx(w.stats.get_value(Stat.ATTACK_SPEED),1.5), "Flurry replaces defense")
	t.check(sim.start(w,slots[1],w) and sim.start(w,slots.back(),foe), "Battle Rage and basic attack")
	sim.advance(2.0)
	t.check(w.adrenaline == 2, "one extra adrenaline on landed basic")

	slots = r.loadout.slots
	t.check(sim.start(r,slots[0],r) and is_equal_approx(r.stats.get_value(Stat.RECHARGE_RATE),1.2) and is_equal_approx(r.stats.get_value(Stat.ATTACK_SPEED),1.33), "Tiger's Reflexes")
	t.check(sim.start(r,slots[1],r) and is_equal_approx(r.stats.get_value(Stat.BLOCK_CHANCE),0.5), "Monkey's Agility scales block")
	t.check(sim.start(r,slots.back(),foe) and r.has_status(&"dancing_strike"), "basic preserves empowerment")
	sim.advance(2.0)
	var attack := SkillSlotState.new(preload("res://content/skills/keen_strike.tres"))
	r.loadout.slots.append(attack)
	t.check(sim.start(r,attack,foe) and not r.has_status(&"dancing_strike") and r.action.modifiers.magnitude(EmpowermentModifier.Stat.DAMAGE,20)==30, "stance replacement refreshes one attack bonus")
	sim.advance(2.0)
	r.health = 20
	for i in 4: r.apply_status(preload("res://content/statuses/poison.tres"),foe.id,1)
	t.check(sim.start(r,slots[2],r) and r.health == 86 and r.in_category(StatusDefinition.Category.AILMENT).size()==1, "bandage counts only removed stacks")
	var ctx := EffectContext.new(0,r,r,slots[2].definition,sim.events)
	ctx.cleanse(1)
	slots[2].definition.effects[0].resolve(ctx)
	t.check(r.health == 116, "bandage heals without ailments")

	var expedition := Run.new()
	expedition.unlock("Crown")
	expedition.start(17,32,0,[],"Ranger","","","",[],"wild_strikes")
	var loaded := Run.new()
	t.check(loaded.restore(JSON.parse_string(JSON.stringify(expedition.snapshot()))) and loaded.party.setup.equipped_passive("Ranger").id == &"wild_strikes", "Ranger passive survives reload")
	setup.equip_passive("Ranger","choice/wild_strikes/hero/Ranger")
	sim = BattleSimulation.new(setup.snapshot(),t.Passive.new())
	r = sim.state.units[1]
	foe = sim.state.units[3]
	r.energy = 1
	var action := ActiveAction.new(r.loadout.slots.back(),foe.id,0,1)
	ctx = EffectContext.new(0,r,foe,action.skill,sim.events,action)
	for i in 3: ctx.apply_status(preload("res://content/statuses/poison.tres"),2)
	t.check(r.energy == 3, "Wild Strikes refunds once per action")
	return true
