extends SceneTree

## Compare fixed solo routes without equipping loot or spending rank points.
const Run = preload("res://expedition/run.gd")

func _initialize() -> void:
	print("hero,seed,mode,level,node,ticks,outcome,hp,healing")
	for hero in Run.CLASSES:
		for mode in [0, 2]:
			for seed_id in range(1, 13):
				var game := Run.new()
				game.start(seed_id, 32, mode, [], hero)
				for level in range(1, 4):
					var site := -1
					for i in range(1, 32):
						if game.world.sites[i].kind == "Battle" and game.available(i):
							site = i
							break
					if site < 0:
						break
					var sim := BattleSimulation.new(game.battle(site), PriorityAI.new())
					game.party.apply(sim.state)
					if level == 1 and "--wounded" in OS.get_cmdline_user_args():
						sim.state.units[0].health = sim.state.units[0].definition.max_health / 2
					sim.advance(120)
					var healing := 0
					for event in sim.events:
						if event.kind == BattleEvent.HEAL and event.target_id == 0:
							healing += event.amount
					print("%s,%d,%d,%d,%d,%d,%s,%d,%d" % [hero,seed_id,mode,level,site,sim.state.tick,sim.state.outcome,sim.state.units[0].health,healing])
					if sim.state.outcome != "Victory":
						break
					game.party.victory(sim.state, 100)
					game.cleared.append(site)
	quit()
