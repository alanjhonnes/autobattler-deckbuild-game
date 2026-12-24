extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const RAID = preload("res://content/encounters/bombardier.tres")


func run(t) -> bool:
	var setup := Setup.new(RAID)
	setup.toggle_manual(&"mark")
	setup.toggle_manual(&"interrupt")
	var sim := BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	var ranger := sim.state.units[1]
	var cleric := sim.state.units[2]
	sim.step()
	t.check(ranger.action.skill.id == &"basic_attack", "all reserved falls back to basic")
	t.check(not RAID.party[1].priorities[0].manual_only,"authoring data unchanged")
	t.check(not sim.queue_skill(1,0,3),"queue while attacking")
	t.check(not sim.queue_skill(1,1,4),"replace with interrupt")
	t.check(sim.queue_skill(1,0,0) != "" and ranger.pending.target_id == 4,"invalid replacement keeps order")
	t.check(sim.queue_skill(3,0,0) != "" and sim.queue_skill(1,2,4) != "","no enemy or fallback orders")
	t.check(sim.queue_skill(0,0,4) == "Insufficient adrenaline","must afford at submission")
	t.check(not sim.queue_skill(2,0,1),"manual heal bypasses health preference")
	t.check(cleric.pending != null and ranger.pending != null and ranger.energy == 50,"independent queues without payment")
	sim.set_focus(5)
	sim.advance(1.3)
	t.check(ranger.pending == null and ranger.action.target_id == 4 and ranger.energy == 41,"manual ignores focus and pays once")
	t.check(cleric.action != null and cleric.action.skill.id == &"heal","manual heal after Aegis")
	sim.advance(1)
	t.check(sim.state.units[4].loadout.get_slot(0).remaining > 0,"manual interrupt resolves")
	t.check(sim.queue_skill(1,1,4) == "Skill on cooldown","cooldown rejection")
	sim.advance(1)
	t.check(ranger.action.skill.id == &"basic_attack" and ranger.action.target_id == 5,"automation resumes")

	setup.equip("Warrior",&"brace")
	sim = BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	var warrior := sim.state.units[0]
	ranger = sim.state.units[1]
	warrior.delays.append(AftercastState.new(60))
	ranger.delays.append(AftercastState.new(60))
	sim.queue_skill(0,1,0)
	sim.queue_skill(1,0,4)
	sim.step()
	t.check(warrior.status_value(&"Guard") > 0 and warrior.pending == null and warrior.delays.size() == 1,"instant during aftercast")
	t.check(ranger.pending != null and not ranger.action,"timed order waits")
	sim.state.units[4].health = 0
	sim.state.units[4].clear_temporary()
	sim.advance(1)
	t.check(ranger.pending == null and ranger.action.target_id == 3 and ranger.energy == 50,"dead target releases AI")
	var dropped := false
	for event in sim.events:
		if event.kind == &"dropped" and event.detail == "Target defeated":
			dropped = true
	t.check(dropped,"dead target explained")
	for result in ["Insufficient energy","Skill on cooldown","Cancelled"]:
		sim = BattleSimulation.new(setup.snapshot(),t.Passive.new())
		ranger = sim.state.units[1]
		sim.queue_skill(1,0,3)
		match result:
			"Insufficient energy":
				ranger.energy = 0
			"Skill on cooldown":
				ranger.loadout.get_slot(0).start_cooldown()
			_:
				sim.cancel_pending(1)
		sim.step()
		t.check(ranger.pending == null and ranger.action == null and sim.events.back().detail == result,"clear order " + result)
	setup.equip("Cleric",&"mark")
	t.check(setup.snapshot().party[2].priorities.back().manual_only,"reservation follows copy")
	setup.unequip(&"mark")
	t.check(not setup.reserved.has(&"mark"),"unequipping clears reservation")
	return true
