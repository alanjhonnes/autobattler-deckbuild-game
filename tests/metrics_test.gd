extends RefCounted

const Metrics = preload("res://combat/simulation/battle_metrics.gd")


func run(t) -> bool:
	var sim: BattleSimulation = t.battle()
	var u := sim.state.units
	var metrics := Metrics.new(3)
	t.check(Metrics.rate(0,0) == 0.0 and Metrics.rate(30,90) == 20.0,"simulation seconds")
	var support := EffectContext.new(0,u[2],u[0],u[2].definition.basic_attack,sim.events)
	var incoming := EffectContext.new(0,u[3],u[0],u[3].definition.basic_attack,sim.events)
	support.protect(6,6.0)
	u[0].apply_status(preload("res://content/statuses/guard.tres"), 0, 12)
	incoming.hit(15,0,&"")
	incoming.hit(10,0,&"")
	support.heal(30)
	var attack := EffectContext.new(0,u[1],u[3],u[1].definition.basic_attack,sim.events)
	attack.hit(1000,30,&"")
	for event in sim.events:
		metrics.record(event)
	t.check(metrics.team.damage == 460 and metrics.heroes[1].damage == 460,"exclude overkill and bonus double counting")
	t.check(metrics.team.blocked == 21 and metrics.heroes[0].blocked == 9 and metrics.heroes[2].blocked == 12,"attribute combined mitigation")
	t.check(metrics.heroes[0].taken == 2 and metrics.heroes[2].healing == 2,"effective healing and damage")
	var poison := BattleEvent.new(60,3,0,"Poison",BattleEvent.PERIODIC_DAMAGE)
	poison.amount = 3
	metrics.record(poison)
	t.check(metrics.team.taken == 5 and metrics.team.damage == 460,"enemy poison is incoming")
	poison.actor_id = 0
	poison.target_id = 3
	metrics.record(poison)
	t.check(metrics.team.damage == 463 and metrics.heroes[0].damage == 3,"credit periodic damage")
	for encounter in ["bombardier","burrowers"]:
		sim = BattleSimulation.new(load("res://content/encounters/"+encounter+".tres"),PriorityAI.new())
		sim.advance(90)
		metrics = Metrics.new(sim.state.party_size)
		for event in sim.events:
			metrics.record(event)
		var missing := 0
		for unit in sim.state.units:
			if unit.hostile:
				missing += unit.definition.max_health - unit.health
		t.check(metrics.team.damage == missing,"all targets counted")
	return true
