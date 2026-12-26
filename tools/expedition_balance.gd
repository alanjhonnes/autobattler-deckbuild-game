extends SceneTree

const Run = preload("res://expedition/run.gd")

func _initialize() -> void:
	for hero in Run.STARTERS:
		for seed_id in [561,778,1491]:
			for policy in ["direct","detour","guardian"]:
				simulate(seed_id,hero,policy)
	quit()

func simulate(seed_id: int, hero: String, policy: String) -> void:
	var game := Run.new()
	game.start(seed_id,32,0,[],hero)
	var route := PackedStringArray()
	var seconds := 0.0
	var battles := 0
	while game.phase=="atlas":
		var best := -1
		var score := -INF
		for i in game.world.sites.size():
			if not game.available(i):
				continue
			var site := game.world.sites[i]
			var value: float = -site.pos.length()
			if policy != "direct" and game.threat < 9:
				if site.kind == "Recruitment" and game.party.active.size()<3:
					value += 150
				if site.kind == "Battle":
					value += 50
				if site.kind == "Boss":
					value -= 120
			if policy == "guardian" and game.guardians==0 and game.threat>=5 and site.kind=="Boss" and i!=game.world.boss:
				value += 400
			if value > score:
				score = value
				best = i
		if not game.commit(best):
			printerr("No reachable node")
			quit(1)
			return
		route.append(game.world.title(best))
		if game.phase=="fight":
			var previous: BattleState
			for encounter in game.combat_route(best):
				var simulation := BattleSimulation.new(encounter,PriorityAI.new())
				if previous:
					Run.Party.carry_between_fights(simulation.state,previous)
				else:
					game.party.apply(simulation.state)
				simulation.advance(180)
				previous = simulation.state
				battles += 1
				seconds += float(previous.tick)/BattleState.HZ
				if previous.outcome != "Victory":
					break
			if not game.resolve(previous):
				printerr("Timeout at ",best)
				quit(1)
				return
		if game.phase in ["legacy","reward"]:
			game.claim(game.offers[0])
		if game.phase=="camp":
			game.phase="atlas"
	print("%d %s %s %s lv%d %s | %d battles, %.1fs combat, %d guardians, Threat %d/%d | %s" % [
		seed_id,hero,policy,game.phase,game.party.setup.level,game.party.active,battles,seconds,
		game.guardians,game.threat,game.world.limit," > ".join(route)])
