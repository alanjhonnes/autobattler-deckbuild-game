extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://party/adventure.gd")
const Store = preload("res://app/save_store.gd")
const TABLE = Setup.TABLE

func run(t) -> bool:
	var setup := Setup.new(t.ENCOUNTER)
	t.check(TABLE.valid() and TABLE.thresholds[19] == 140600, "level table")
	var run_state := Run.new(setup)
	var camps: Array[int] = []
	var path := "res://.godot/run_test_%d.json" % Time.get_ticks_usec()
	for i in 80:
		var fight := run_state.current()
		t.check(fight.enemy_level == mini(20,1 + floori(i/4.0)), "scheduled level %d" % i)
		var state := BattleState.new(fight)
		run_state.apply_resources(state)
		var front := state.units[0]
		if i == 3:
			front.apply_status(preload("res://content/statuses/guard.tres"),1,12)
			front.health = 100
			front.energy = 9.125
			front.adrenaline = 2
			front.loadout.slots[0].work_remaining = 4.5
			state.units[1].health = 0
		if i == 4:
			t.check(front.status_value(&"Guard")==12 and front.statuses[0].source_id==1,"checkpoint restores Guard and caster")
			t.check(front.health == 140 and front.definition.max_health == 230 and state.units[1].health == 0,"preserve injury and death")
			t.check(front.energy == 9.125 and front.adrenaline == 2 and front.loadout.slots[0].work_remaining == 4.5,"carry across level")
			t.check(front.definition.attack == 10,"level gain leaves sword damage unchanged")
		if i == 10:
			t.check(front.health == front.definition.max_health and state.units[1].health > 0 and front.energy == front.definition.max_energy and front.adrenaline == 0 and not front.loadout.slots[0].remaining, "rest")
		state.outcome = "Victory"
		run_state.resolve(i,state)
		run_state.resolve(i,state)
		if i in [3,9,75]:
			t.check(Store.write(path,run_state.serialize()), "write autosave")
			var restored := Run.new(setup)
			t.check(restored.restore(Store.read(path)) and restored.completed == i+1 and restored.xp == run_state.xp,"resume exactly once")
			if i == 3:
				var invalid := restored.serialize()
				var entry: Dictionary = invalid.resources[String(front.definition.instance_id)]
				entry.cooldowns[front.loadout.slots[0].binding_id] = -1
				t.check(not restored.restore(invalid) and restored.completed == 4,"bad timer leaves Adventure checkpoint intact")
				invalid = restored.serialize()
				invalid.resources[String(front.definition.instance_id)].energy = NAN
				t.check(not restored.restore(invalid),"Adventure rejects nonfinite energy")
			run_state = restored
		if run_state.at_camp:
			camps.append(i+1)
			run_state.at_camp = false
		if i == 75:
			t.check(run_state.xp == 140600 and run_state.party.builds.Warrior.remaining() == 200,"cap at final camp")
			run_state.party.builds.Warrior.adjust("Strength",1)
			var restored := Run.new(setup)
			t.check(restored.restore(run_state.serialize()) and not restored.at_camp and restored.party.builds.Warrior.remaining() == 197,"resume post camp")
	t.check(camps == [10,20,30,40,50,60,70,76] and run_state.finished,"all camps and victory")
	t.check(not run_state.restore({"version":1,"completed":999}),"bad save")
	run_state.restart()
	var loss := BattleState.new(run_state.current())
	loss.outcome = "Defeat"
	run_state.resolve(0,loss)
	t.check(run_state.finished and run_state.xp == 0 and not run_state.restore(run_state.serialize()),"defeat closes run")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var invalid := Run.new(setup)
	var bad := invalid.serialize()
	bad.xp = 2000
	t.check(not invalid.restore(bad),"reject unearned XP")
	for hero in setup.formation:
		for option in Setup.CATALOG.professions:
			if option != setup.builds[hero].primary:
				setup.set_secondary(hero,option.title)
				var build := setup.builds[hero]
				for key in option.attributes:
					t.check(build.adjust(key,1) and build.adjust(key,-1),"secondary refund " + key)
	setup.reset()
	var old := setup.serialize()
	old.version = 1
	t.check(not setup.restore(old) and setup.builds.Warrior.remaining() == 13,"old schema rejected without changing state")
	setup.set_level(20)
	var start_at_cap := Run.new(setup)
	t.check(start_at_cap.fights[0].enemy_level == 20 and TABLE.reward(20,0) == 0, "level 20 opening")
	t.check(start_at_cap.fights[0].enemies[0].attack == roundi(16 * TABLE.damage_factor(20)),"enemy attack scaled once")
	var ranger := setup.builds.Ranger
	for key in ranger.attributes():
		for i in 20:
			ranger.adjust(key,1)
		var dart := ranger.tuned(setup.rules[&"venom_dart"].skill)
		t.check(dart.effects[0].hit.amount == 36 and dart.effects[0].on_hit[0].damage_per_second == (3 if key == "Marksmanship" else 9),"independent dart scaling")
	t.check(ranger.remaining() == 0 and setup.snapshot().party[0].max_health == 950,"max ranks")
	t.check(t.ENCOUNTER.enemies[0].max_health == 460 and t.ENCOUNTER.enemies[0].attack == 16,"enemy resources immutable")
	for level in [1,10,20]:
		_simulate(t,level)
	return true


func _simulate(t,level: int) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	setup.set_level(level)
	var run_state := Run.new(setup)
	var ticks := 0
	var damage := 0
	var healing := 0
	while not run_state.finished:
		if run_state.completed == 0 or run_state.at_camp:
			for build in run_state.party.builds.values():
				for key in build.attributes():
					while build.adjust(key,1):
						pass
			run_state.at_camp = false
		var sim := BattleSimulation.new(run_state.current(),PriorityAI.new())
		run_state.apply_resources(sim.state)
		sim.advance(120)
		if not sim.state.outcome:
			t.check(false,"simulation timeout")
			break
		ticks += sim.state.tick
		for event in sim.events:
			if event.actor_id < 3:
				if event.kind == &"hit":
					damage += event.amount + event.bonus
				if event.kind == &"heal":
					healing += event.amount
		run_state.resolve(run_state.completed,sim.state)
	t.check(run_state.completed == 80, "autobattle reaches victory from %d" % level)
	print("Auto start ",level," wins ",run_state.completed," seconds ",ticks/60.0," damage ",damage," healing ",healing)
