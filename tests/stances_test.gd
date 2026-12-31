extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const STANCES := {
	"Warrior": ["berserkers_fury", "Strength"],
	"Ranger": ["hunters_fury", "Marksmanship"],
	"Cleric": ["divine_protection", "Protection"],
	"Paladin": ["iron_resolve", "Valor"],
	"Sorcerer": ["arcane_acceleration", "Channeling"],
	"Warlock": ["dark_focus", "Disruption"],
}

func run(t) -> bool:
	for hero in STANCES:
		for rank in [0, 10, 20]:
			check_stance(t, hero, rank)
	check_switch(t)
	check_block(t)
	t.check(replay(t, 24) == replay(t, 144), "block rolls repeat across frame rates")
	return true

func check_stance(t, hero: String, rank: int) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	setup.set_level(20)
	if hero != "Warrior": setup.set_primary("Warrior", hero)
	# Isolate stance values from Guard and cooldown effects granted by passives.
	setup.equip_passive("Warrior", "")
	var key := StringName(STANCES[hero][0])
	setup.builds.Warrior.ranks[STANCES[hero][1]] = rank
	t.check(setup.equip("Warrior", key, 0), "equip " + hero)
	var sim := BattleSimulation.new(setup.snapshot(), t.Passive.new())
	var actor := sim.state.units[0]
	var enemy := sim.state.units[3]
	var slot := actor.loadout.slots[0]
	var other := actor.loadout.slots[1]
	other.remaining = 1200
	var energy := actor.energy
	actor.delays.append(AftercastState.new(30))
	t.check(not sim.start(actor, slot, sim.state.units[1]), "self only")
	t.check(sim.start(actor, slot, actor) and actor.action == null and actor.energy == energy - 5, "instant during aftercast")
	var duration := 360 + 12 * rank
	t.check(actor.status_time(key) == duration and slot.remaining == 1080, "duration and cooldown " + hero)
	var context := EffectContext.new(0, actor, enemy, actor.definition.basic_attack, sim.events)
	match hero:
		"Warrior":
			actor.definition.basic_attack.effects[0].resolve(context)
			t.check(context.damage == 13, "weapon multiplier")
			enemy.apply_status(preload("res://content/statuses/mark.tres"), actor.id)
			other.definition.effects[0].resolve(context)
			t.check(context.last_hit.amount == roundi((roundi(13 * 3.12 * (1 + rank * 0.1)) + 47) * 1.1), "weapon bonus and rank")
		"Ranger":
			t.check(is_equal_approx(actor.activation_time(actor.definition.basic_attack), 1.3/1.33), "faster bow")
		"Paladin":
			context = EffectContext.new(0, enemy, actor, enemy.definition.basic_attack, sim.events)
			t.check(context.hit(90, 0, &"").amount == 30, "200 armor")
		"Warlock":
			t.check(is_equal_approx(actor.activation_time(other.definition), 0.4/1.4), "faster Silence")
		"Cleric":
			t.check(is_equal_approx(actor.stats.get_value(CombatStat.Type.BLOCK_CHANCE), 0.35), "block chance")
	sim.advance(duration / 60.0)
	var elapsed := duration * 3 / 2 if hero == "Sorcerer" else duration
	t.check(not actor.has_status(key) and slot.remaining == 1080 - elapsed and other.remaining == 1200 - elapsed, "expiry and recharge " + hero)
	sim.step()
	t.check(slot.remaining == 1079 - elapsed, "normal recharge resumes")

func check_switch(t) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	setup.set_secondary("Warrior", "Ranger")
	setup.equip("Warrior", &"berserkers_fury", 0)
	setup.equip("Warrior", &"hunters_fury", 1)
	var sim := BattleSimulation.new(setup.snapshot(), PriorityAI.new())
	sim.step()
	var actor := sim.state.units[0]
	t.check(actor.has_status(&"berserkers_fury") and PriorityAI.new().choose(actor, sim.state).slot != actor.loadout.slots[1], "AI waits")
	actor.apply_status(preload("res://content/statuses/guard.tres"), 0, 12)
	t.check(sim.queue_skill(0, 1, -1).is_empty(), "queue self without target")
	sim.step()
	t.check(actor.has_status(&"hunters_fury") and not actor.has_status(&"berserkers_fury") and actor.has_status(&"Guard") and actor.loadout.slots[0].remaining == 1079, "manual replacement keeps buffs and cooldowns")
	var saved := setup.serialize()
	saved.version = 3
	saved.copies.erase("dark_focus")
	var restored := Setup.new(t.ENCOUNTER)
	t.check(restored.restore(saved) and restored.rules.has(&"dark_focus") and restored.bars == setup.bars, "migrate old reserve")
	t.check(restored.restore(saved, false) and not restored.rules.has(&"dark_focus"), "no free Expedition copies")
	setup.set_secondary("Warrior", "")
	t.check(setup.owner(&"hunters_fury").is_empty() and setup.equip("Ranger", &"hunters_fury"), "transfer stance")

func check_block(t) -> void:
	var sim: BattleSimulation = t.battle()
	var actor := sim.state.units[3]
	var target := sim.state.units[0]
	var status := preload("res://content/statuses/divine_protection.tres").duplicate(true) as StatusDefinition
	status.modifiers[CombatStat.Type.BLOCK_CHANCE] = 1.0
	target.apply_status(status, target.id)
	target.apply_status(preload("res://content/statuses/guard.tres"), 0, 12)
	target.apply_status(preload("res://content/statuses/mark.tres"), 0)
	var context := EffectContext.new(0, actor, target, actor.definition.basic_attack, sim.events)
	actor.definition.basic_attack.effects[0].resolve(context)
	t.check(not context.last_hit.landed and not target.has_status(&"Poison"), "blocked Venom Strike")
	context.hit(10, 8, &"Mark")
	t.check(target.has_status(&"Mark") and target.has_status(&"Guard") and context.damage == 0, "block preserves Guard and Mark")
	var metrics := Metrics.new(3)
	for event in sim.events: metrics.record(event)
	t.check(metrics.team.blocked == 34 and metrics.team.taken == 0, "block attribution")
	target.remove_status(status.id)
	t.check(context.hit(20, 0, &"").amount == 4, "zero chance uses Guard and armor")

func replay(t, fps: int) -> Array:
	var sim := BattleSimulation.new(t.ENCOUNTER, t.Passive.new())
	var target := sim.state.units[0]
	target.apply_status(preload("res://content/statuses/divine_protection.tres"), target.id)
	var context := EffectContext.new(0, sim.state.units[3], target, null, sim.events)
	var rolls := []
	for second in 5:
		for frame in fps: sim.advance(1.0 / fps)
		for i in 10: rolls.append(context.hit(1, 0, &"").landed)
	t.check(rolls.has(true) and rolls.has(false), "mixed seeded blocks")
	return rolls
