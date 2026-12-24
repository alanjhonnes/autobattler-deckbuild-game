extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const RAID = preload("res://content/encounters/bombardier.tres")
const SWARM = preload("res://content/encounters/burrowers.tres")


func run(t) -> bool:
	var sim := BattleSimulation.new(RAID,PriorityAI.new())
	var u := sim.state.units
	t.check(not sim.set_focus(0) and not sim.set_focus(6),"reject invalid focus")
	sim.set_focus(4)
	sim.step()
	t.check(u[1].action.target_id == 4 and u[2].action.target_id == 0,"focus ignores Aegis")
	t.check(u[4].action.target_ids == [1,2],"lock both rear slots")
	sim.set_focus(5)
	t.check(u[1].action.target_id == 4,"no mid-cast redirect")
	sim.advance(2.5)
	t.check(u[4].loadout.get_slot(0).remaining > 0 and u[4].action.skill.id == &"raid","interrupt outside focus starts recovery")
	t.check(u[4].has_status(&"Mark") and not u[5].has_status(&"Mark"),"separate statuses")
	sim.advance(60)
	t.check(sim.state.focus_id == -1 and not sim.set_focus(5),"dead focus cleared")

	sim = BattleSimulation.new(RAID,t.Passive.new())
	u = sim.state.units
	var barrage := u[4].loadout.get_slot(0)
	t.check(not sim.start(u[4],barrage,u[0]),"no front barrage")
	t.check(sim.start(u[4],barrage,u[1]),"barrage accepted")
	sim.advance(4)
	for i in 3:
		t.check(u[i].definition.max_health - u[i].health == (0 if i == 0 else 48),"rear damage only")
	sim = BattleSimulation.new(RAID,t.Passive.new())
	u = sim.state.units
	sim.start(u[4],u[4].loadout.get_slot(0),u[1])
	u[1].health = 0
	sim.advance(4)
	t.check(u[2].health == 92,"second target survives first target loss")

	var setup := Setup.new(SWARM)
	setup.equip("Warrior",&"brace",0)
	setup.equip("Warrior",&"sweep",1)
	sim = BattleSimulation.new(setup.snapshot(),t.Passive.new())
	u = sim.state.units
	var warrior := u[0]
	t.check(not sim.start(warrior,warrior.loadout.get_slot(0),u[1]),"brace self only")
	sim.start(warrior,warrior.loadout.get_slot(0),warrior)
	t.check(warrior.status_value(&"Guard") == 12,"guard applied")
	var hit := EffectContext.new(0,u[3],warrior,u[3].definition.basic_attack,sim.events)
	hit.hit(9,0,&"")
	hit.hit(9,0,&"")
	t.check(warrior.status_value(&"Guard") == 0 and warrior.health == 181,"one guard per hit")
	sim.set_focus(3)
	u[3].health = 1
	sim.start(warrior,warrior.loadout.get_slot(1),u[3])
	sim.advance(2)
	t.check(warrior.adrenaline == 1 and u[4].health == 81 and u[5].health == 81,"sweep earns one reward")
	t.check(sim.state.focus_id == -1 and not sim.state.outcome,"one foe down, battle continues")
	for fight in [RAID,SWARM,setup.snapshot()]:
		var baseline := []
		for fps in [24,144]:
			sim = BattleSimulation.new(fight,PriorityAI.new())
			for frame in 90*fps:
				sim.advance(1.0/fps)
				if sim.state.outcome:
					break
			var rows := []
			for event in sim.events:
				rows.append(event.values())
			if fps == 24:
				baseline = rows
				print(fight.title," ",sim.state.outcome," at tick ",sim.state.tick)
			else:
				t.check(rows == baseline,"group deterministic")
			t.check(sim.state.outcome == "Victory","practice victory " + fight.title)
	return true
