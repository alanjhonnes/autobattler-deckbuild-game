extends RefCounted

const Campaign = preload("res://story/campaign.gd")
const Session = preload("res://app/story/session.gd")

func run(t) -> bool:
	for job in Campaign.Region.STARTERS:
		var opening := Campaign.new()
		opening.start(job)
		opening.quest()
		opening.deploy("road",["Hero"])
		var simulation := BattleSimulation.new(opening.encounter(),PriorityAI.new())
		simulation.advance(90.0)
		t.check(simulation.state.outcome == "Victory",job+" can clear the opening alone")
	var game := Campaign.new()
	game.path = "res://.godot/story_%d.json" % Time.get_ticks_usec()
	game.start("Cleric")
	game.quest()
	t.check(game.deploy("road",["Hero"]),"solo road")
	var fight := Session.new(game)
	var state := BattleState.new(fight.current(0))
	state.outcome = "Victory"
	fight.finish(0,state)
	game.quest()
	game.quest()
	t.check(game.data.gold == 35 and game.data.heroes.size() == 2,"quest claimed once")
	t.check(game.buy("divine_protection") and not game.buy("divine_protection") and not game.buy("sweep"),"unique affordable purchases")
	for hero in game.data.heroes:
		game.toggle(hero,"divine_protection")
	game.toggle("Hero","divine_protection",true)
	t.check(not game.deploy("road",["Hero","Mira"]),"mission capacity")
	t.check(game.deploy("wood",["Hero","Mira"]),"two allies")
	var encounter := game.encounter()
	t.check(encounter.party[0].copy_ids[0] != encounter.party[1].copy_ids[0],"independent bindings")
	t.check(encounter.party[0].priorities[0].manual_only and not encounter.party[1].priorities[0].manual_only,"independent controls")
	state = BattleState.new(encounter)
	state.outcome = "Victory"
	state.units[1].health = 0
	game.resolve(game.data.attempt,state)
	t.check(game.data.heroes.Mira.xp > 0,"fallen ally earns XP")
	game.quest()
	var reserve: int = game.data.heroes.Rowan.xp
	t.check(game.deploy("mine",["Mira","Hero"]),"enter mines")
	for i in 3:
		state = BattleState.new(game.encounter())
		state.units[0].health = 99
		state.units[0].energy = 12.5
		state.units[0].loadout.slots[0].work_remaining = 2.5
		state.outcome = "Victory"
		var attempt: int = game.data.attempt
		t.check(game.resolve(attempt,state) and not game.resolve(attempt,state),"one result per battle")
	var gold: int = game.data.gold
	for i in 2:
		var loaded := Campaign.new()
		t.check(loaded.load_slot(game.path) and loaded.data.wave == 3,"resume fight four")
		game = loaded
		state = BattleState.new(game.encounter())
		game.prepare(state)
		t.check(state.units[0].health == 99 and state.units[0].energy == 12.5 and state.units[0].loadout.slots[0].work_remaining == 2.5,"restore resources")
		t.check(game.data.gold == gold and game.data.heroes.Rowan.xp == reserve,"keep earnings and exclude reserves")
	state.outcome = "Defeat"
	game.resolve(game.data.attempt,state)
	t.check(game.data.gold == gold and not game.data.site and not game.data.vitals,"defeat returns to village")
	t.check(game.deploy("road",["Rowan"]),"return to an earlier area with one selected recruit")
	state = BattleState.new(game.encounter())
	t.check(state.units[0].health == state.units[0].max_health,"village fully restores returning heroes")
	var saved_path: String = game.path
	game.path = saved_path + "/missing/slot"
	state.outcome = "Victory"
	game.resolve(game.data.attempt,state)
	t.check(game.dirty and not game.deploy("road",["Hero"]),"write failure blocks progress")
	game.path = saved_path
	t.check(game.save() and game.data.gold == gold+20,"retry writes one set of rewards")
	var restored := Campaign.new()
	t.check(restored.load_slot(saved_path) and restored.data.roster == ["Hero","Mira","Rowan"],"save preserves recruitment order")
	var invalid := restored.data.duplicate(true)
	invalid.heroes.Hero.job = "Missing"
	t.check(not restored.valid(invalid),"reject unknown professions")
	Campaign.Store.write(saved_path,invalid)
	var fallback := Campaign.new()
	t.check(fallback.load_slot(saved_path) and fallback.recovered and fallback.data == restored.data,"recover valid backup")
	t.check(Campaign.Region.gain(100,1,5,4)>Campaign.Region.gain(100,1,5,1),"enemy level affects catch-up")
	t.check(Campaign.Region.gain(100,1,5,4)>Campaign.Region.gain(100,1,1,4),"roster level affects catch-up")
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.path+suffix))
	return true
