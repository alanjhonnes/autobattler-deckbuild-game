extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://expedition/run.gd")

func run(t) -> bool:
	var setup := Setup.new(t.ENCOUNTER)
	var sim := BattleSimulation.new(setup.snapshot(), t.Passive.new())
	var warrior := sim.state.units[0]
	var ranger := sim.state.units[1]
	var cleric := sim.state.units[2]
	var enemy := sim.state.units[3]
	t.check(warrior.loadout.passive == warrior.definition.primary.passive and warrior.loadout.slots.size() == warrior.definition.priorities.size() + 1, "passive outside active bar")
	warrior.adrenaline = 1
	warrior.energy = 10
	var execute := warrior.loadout.slots[0]
	t.check(sim.start(warrior, execute, enemy) and warrior.energy == 10, "no refund at start")
	var interrupt := EffectContext.new(0, enemy, warrior, null, sim.events)
	t.check(interrupt.interrupt() and warrior.energy == 10, "no refund on interruption")
	warrior.adrenaline = 1
	execute.remaining = 0
	sim.start(warrior, execute, enemy)
	var ticks := warrior.action.due
	sim.advance(float(ticks) / BattleState.HZ)
	t.check(is_equal_approx(warrior.energy, 13.0 + ticks * 2.0 / BattleState.HZ), "endurance returns energy once after resolution")

	var shot := EffectContext.new(sim.state.tick, ranger, enemy, null, sim.events)
	t.check(not shot.interrupt() and not enemy.has_status(&"Mark"), "failed interrupt gives no mark")
	enemy.action = ActiveAction.new(enemy.loadout.slots[0], 0, sim.state.tick, 1.0)
	t.check(shot.interrupt() and enemy.has_status(&"Mark") and sim.events.back().skill_id == &"opening_shot", "successful interrupt marks enemy")
	var blessing := EffectContext.new(sim.state.tick, cleric, warrior, null, sim.events)
	warrior.health = 100
	blessing.guard(10)
	blessing.guard(10)
	t.check(warrior.health == 112 and sim.events.back().amount == 6 and sim.events.back().passive, "blessing covers applied and refreshed buffs")
	blessing.poison(3, 1)
	t.check(warrior.health == 112, "ailments are not buffs")

	setup.set_primary("Warrior", "Paladin")
	setup.set_primary("Ranger", "Sorcerer")
	setup.set_primary("Cleric", "Warlock")
	setup.equip("Warrior", &"iron_resolve", 0)
	setup.equip("Ranger", &"arcane_acceleration", 0)
	sim = BattleSimulation.new(setup.snapshot(), t.Passive.new())
	var paladin := sim.state.units[0]
	var sorcerer := sim.state.units[1]
	var warlock := sim.state.units[2]
	enemy = sim.state.units[3]
	sim.start(paladin, paladin.loadout.slots[0], paladin)
	var attack := EffectContext.new(0, enemy, paladin, null, sim.events)
	t.check(attack.hit(106, 0, &"").amount == 30 and not paladin.has_status(&"Guard"), "stance grants one 16 point guard before armor")
	var stance := sorcerer.loadout.slots[0]
	var other := sorcerer.loadout.slots[1]
	other.remaining = 1200
	sim.start(sorcerer, stance, sorcerer)
	sim.advance(6)
	t.check(stance.remaining == 540 and other.remaining == 540, "afterglow advances other skills by two seconds")
	var self_cast := EffectContext.new(360, sorcerer, sorcerer, stance.definition, sim.events)
	self_cast.apply_status(preload("res://content/statuses/arcane_acceleration.tres"))
	self_cast.apply_status(preload("res://content/statuses/iron_resolve.tres"))
	t.check(other.remaining == 540, "stance replacement does not trigger expiry")
	var drain := EffectContext.new(360, warlock, enemy, null, sim.events)
	warlock.health = 30
	drain.hit(5, 0, &"")
	drain.apply_status(preload("res://content/statuses/withering_hex.tres"), 3)
	drain.hit(0, 0, &"")
	t.check(warlock.health == 30, "soul tithe requires damage and curse")
	drain.hit(5, 0, &"")
	t.check(warlock.health == 34, "soul tithe heals caster")

	var run := Run.new()
	run.start(17, 32, 0, [], "Warrior")
	var party := run.party
	t.check(party.setup.passive_pool.is_empty(), "starter has no free passive")
	party.recruit("Warrior")
	var copy := party.setup.passive_slots["Warrior#2"]
	t.check(party.setup.equip_passive("Warrior", copy) and not party.setup.passive_slots.has("Warrior#2"), "moving a passive vacates its old slot")
	party.recruit("Cleric")
	party.setup.set_secondary("Cleric", "Warrior")
	t.check(not party.setup.equip_passive("Cleric", copy), "secondary never grants passive access")
	party.setup.grant_passive("Warrior")
	t.check(party.setup.equip_passive("Warrior#2", "hero/Warrior"), "two copies equip independently")
	var saved = JSON.parse_string(JSON.stringify(party.serialize()))
	var restored := Run.Party.new()
	t.check(restored.restore(saved, true) and restored.setup.passive_slots == party.setup.passive_slots, "passive ownership survives reload")
	saved.setup.passives["Warrior#2"] = copy
	t.check(not restored.setup.restore(saved.setup, false) and restored.setup.passive_slots == party.setup.passive_slots, "duplicate ownership rejected atomically")
	run.start(17,32,0,[],"Warrior","","","",[],"Cleric")
	t.check(run.party.setup.passive_slots.is_empty(),"locked starting passive rejected")
	run.unlock("Crown")
	run.start(17,32,0,[],"Warrior","","Cleric","",[],"Cleric")
	t.check(run.party.setup.passive_pool.is_empty(),"unlocked secondary passive rejected")
	var legacy = JSON.parse_string(JSON.stringify(run.snapshot()))
	legacy.party.starting_passive = "Cleric"
	legacy.party.setup.passives["Warrior"] = "starter"
	var migrated := Run.new()
	t.check(migrated.restore(legacy) and migrated.party.setup.passive_slots.is_empty() and migrated.party.setup.builds.Warrior.secondary.id==&"Cleric","old foreign passive removed while retaining secondary")
	run.start(17,32,0,[],"Warrior","","","",[],"Warrior")
	t.check(not run.party.setup.grant_passive("Warrior"),"guardian cannot duplicate the chosen native passive")
	var loaded := Run.new()
	var snapshot = JSON.parse_string(JSON.stringify(run.snapshot()))
	t.check(loaded.restore(snapshot) and loaded.party.setup.equipped_passive("Warrior")!=null,"native starting passive survives reload")
	snapshot.profile = []
	t.check(not loaded.restore(snapshot),"reject a saved passive without its milestone")
	return true
