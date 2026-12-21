extends RefCounted


func run(t) -> bool:
	var baseline: Array = []
	for fps in [24, 144]:
		var sim: BattleSimulation = t.battle()
		for frame in fps * 90:
			sim.advance(1.0 / fps)
			if not sim.state.outcome.is_empty():
				break
		var rows := []
		var bonuses := []
		var interrupted := false
		var ends := 0
		for event in sim.events:
			rows.append(event.values())
			if event.kind == &"hit" and event.skill == "Execute":
				bonuses.append(event.bonus)
			if event.kind == &"interrupt":
				interrupted = true
			if event.kind == &"end":
				ends += 1
		for unit in sim.state.units:
			rows.append(unit.health)
		t.check(bonuses.size() >= 2 and bonuses[0] > 0 and bonuses[1] == 0, "first two Executes")
		t.check(interrupted, "real AI interrupts the charge")
		t.check(ends == 1 and sim.state.outcome == "Victory", "bounded battle")
		var count := sim.events.size()
		sim.step()
		t.check(sim.events.size() == count, "terminal state")
		if baseline.is_empty():
			baseline = rows
		else:
			t.check(rows == baseline, "same events at different frame rates")
		print("Battle at %d fps, tick %d, bonuses %s" % [fps, sim.state.tick, bonuses])
	return true
