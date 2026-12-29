extends RefCounted

const Run = preload("res://expedition/run.gd")

class Passive extends PriorityAI:
	func choose(_actor: CombatantState, _state: BattleState) -> Choice:
		return null

func fight(hero: String, attribute := "", rank := 0, ally := false) -> BattleSimulation:
	var game := Run.new()
	game.start(17, 32, 0, [], hero)
	if ally:
		game.party.recruit("Cleric")
	if attribute:
		game.party.setup.builds[hero].ranks[attribute] = rank
	return BattleSimulation.new(game.battle(1), Passive.new())

func run(t) -> bool:
	var orders := {
		"Warrior": ["lions_fortitude","execute"],
		"Ranger": ["interrupt","life_flask","mark"],
		"Paladin": ["hammerfall","rally","sacred_ward","replenishing_strike"],
		"Sorcerer": ["arcane_barrier","arcane_renewal","fireball","flame_lance"],
	}
	var game := Run.new()
	for hero in orders:
		var roster := game.starting_party(hero)
		t.check(PackedStringArray(roster.setup.bars[hero]) == PackedStringArray(orders[hero]), hero + " priorities")
		var sim := fight(hero)
		var actor := sim.state.units[0]
		var rule := roster.skills[Run.STARTER_HEALS[hero]] as SkillRule
		var threshold: int = {"Warrior":70,"Ranger":70,"Paladin":90,"Sorcerer":80}[hero]
		actor.definition.max_health = 100
		actor.health = threshold
		t.check(not rule.matches(actor,sim.state.units[1],sim.state), hero + " strict threshold")
		actor.health -= 1
		t.check(rule.matches(actor,sim.state.units[1],sim.state), hero + " checks caster")
	warrior(t)
	ranger(t)
	paladin(t)
	sorcerer(t)
	legacy(t)
	return true

func warrior(t) -> void:
	var sim := fight("Warrior","Strength",5)
	var actor := sim.state.units[0]
	var slot := actor.loadout.slots[0]
	actor.health = 132
	actor.adrenaline = 2
	t.check(not sim.start(actor,slot,actor), "requires three adrenaline")
	actor.adrenaline = 3
	t.check(PriorityAI.new().choose(actor,sim.state).slot == slot, "heal before Execute")
	t.check(sim.start(actor,slot,actor) and actor.health == 177 and actor.adrenaline == 0, "Strength healing")
	t.check(slot.remaining == BattleState.ticks(10), "Fortitude cooldown")

func ranger(t) -> void:
	var sim := fight("Ranger","Wilderness Survival",1)
	var actor := sim.state.units[0]
	actor.health = 70
	var energy := actor.energy
	t.check(sim.start(actor,actor.loadout.slots[1],actor) and actor.energy == energy-5, "flask cost")
	sim.advance(0.95)
	t.check(actor.health == 70, "no immediate flask tick")
	sim.advance(7.05)
	t.check(actor.health == 114 and actor.statuses.is_empty(), "eight ticks retain fractional gains")
	var game := Run.new()
	game.start(17,32,0,[],"Ranger")
	sim = BattleSimulation.new(game.battle(1),Passive.new())
	actor = sim.state.units[0]
	actor.health = 70
	sim.start(actor,actor.loadout.slots[1],actor)
	sim.advance(3)
	game.party.victory(sim.state,0)
	var next := BattleState.new(game.battle(1))
	game.party.apply(next)
	t.check(next.units[0].health == 85 and next.units[0].has_status(&"life_flask"), "flask healing continues between fights")
	t.check(next.units[0].statuses[0].remaining == BattleState.ticks(5), "flask keeps five seconds")
	t.check(next.units[0].loadout.slots[1].remaining == BattleState.ticks(9), "flask cooldown persists")

func paladin(t) -> void:
	var sim := fight("Paladin","Valor",5)
	var actor := sim.state.units[0]
	var enemy := sim.state.units[1]
	var slot := actor.loadout.slots[3]
	actor.health = 100
	var energy := actor.energy
	t.check(sim.start(actor,slot,enemy) and actor.energy == energy-5, "strike cost")
	sim.advance(4)
	t.check(enemy.health == enemy.definition.max_health-roundi(actor.definition.attack * 2.4) and actor.health == 115, "Replenishing Strike damage and Valor healing")
	t.check(not slot.is_ready(), "strike recovery")
	sim.advance(5)
	enemy.apply_status(preload("res://content/statuses/guard.tres"),enemy.id,100)
	sim.start(actor,slot,enemy)
	sim.advance(8)
	t.check(actor.health == 115, "fully blocked strike cannot heal")
	enemy.health = 1
	sim.start(actor,slot,enemy)
	sim.advance(4)
	t.check(actor.health == 130 and sim.state.outcome == "Victory", "killing blow heals")

func sorcerer(t) -> void:
	var sim := fight("Sorcerer","Channeling",5,true)
	var actor := sim.state.units[0]
	var slots := actor.loadout.slots
	var enemy := sim.state.units[2]
	actor.health = 50
	t.check(sim.start(actor,slots[1],actor) and actor.health == 50 and actor.energy == 75, "buff excludes itself")
	t.check(slots[1].remaining == BattleState.ticks(12), "renewal cooldown")
	sim.start(actor,slots[0],actor)
	sim.advance(2)
	t.check(actor.health == 62, "one heal across multiple allies")
	sim.start(actor,slots[2],enemy)
	sim.advance(2)
	t.check(actor.health == 71, "Fireball heals caster")
	sim.start(actor,slots[3],enemy)
	actor.end_action(false)
	t.check(actor.health == 71, "interrupted spell gives no healing")
	sim.start(actor,slots[4],enemy)
	sim.advance(4)
	t.check(actor.health == 71 and not actor.has_status(&"arcane_renewal"), "free action and buff expiry")
	sim.start(actor,slots[3],enemy)
	sim.advance(2)
	t.check(actor.health == 71, "no healing after expiry")
	sim = fight("Sorcerer")
	actor = sim.state.units[0]
	actor.health = 60
	sim.start(actor,actor.loadout.slots[1],actor)
	sim.start(actor,actor.loadout.slots[3],sim.state.units[1])
	sim.state.units[1].health = 0
	sim.advance(2)
	t.check(actor.health == 60, "canceled cast gives no healing")

func legacy(t) -> void:
	var game := Run.new()
	game.unlock("lions_fortitude")
	game.start(17,32,0,[],"Ranger","lions_fortitude","Warrior")
	t.check(game.party.setup.owner("lions_fortitude")=="Ranger", "basic secondary available before guardian")
	t.check("Sorcerer" not in game.starting_secondaries("Ranger"), "advanced secondary requires a discovery")
	game.unlock("Cross-training")
	game.start(17,32,0,[],"Ranger","lions_fortitude","Warrior")
	t.check(game.party.setup.owner("lions_fortitude") == "Ranger", "secondary legacy pick")
	game.start(17,32,0,[],"Warrior","lions_fortitude")
	var setup := game.party.setup
	var spare := &"lions_fortitude#2"
	t.check(setup.copies.has(spare) and not setup.owner(spare), "legacy spare in inventory")
	game.party.recruit("Warrior")
	var recruit: String = setup.formation.back()
	t.check(setup.bars[recruit].size() == 1 and setup.equip(recruit,spare), "later recruit needs spare")
	game.party.timers["copy/lions_fortitude"] = 42
	var restored := Run.new()
	t.check(restored.restore(JSON.parse_string(JSON.stringify(game.snapshot()))), "restore duplicate copies")
	var state := BattleState.new(restored.battle(1))
	restored.party.apply(state)
	t.check(state.units[0].loadout.slots[0].remaining == 42 and state.units[1].loadout.slots[1].is_ready(), "independent cooldowns")
