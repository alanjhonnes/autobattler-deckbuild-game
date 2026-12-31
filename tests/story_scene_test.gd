extends SceneTree

const ContinueButton = preload("res://app/continue_button.gd")
var failed := false
var main
var flow

func _initialize() -> void:
	run.call_deferred()

func press(key: String) -> void:
	var button := main.screen.find_child(key,true,false) as Button
	if not button or button.disabled:
		failed = true
		printerr("FAIL missing action ",key)
		return
	button.pressed.emit()

func capture(id: String) -> void:
	await process_frame
	await process_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/story_"+id+".png")

func _check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		printerr("FAIL ",detail)

func _build_tab() -> void:
	press("Build")
	await capture("build")
	var editor = flow.page.canvas.get_node("BuildEditor")
	var game = flow.game
	var hero: Dictionary = game.data.heroes.Hero
	var original := hero.bar.duplicate() as Array
	press("Modesweep")
	_check("sweep" in hero.manual,"Build manual toggle")
	press("Slot0")
	press("Slot1")
	_check(hero.bar[1]=="sweep" and "sweep" in hero.manual,"move manual skill")
	press("Slot1")
	press("Slot0")
	press("Modesweep")
	_check(hero.bar==original and "sweep" not in hero.manual,"restore priority and mode")
	press("Slot-1")
	press("ReturnSkill")
	_check(hero.passive=="","return passive")
	press("Availablewarriors_endurance")
	press("Slot-1")
	_check(hero.passive=="warriors_endurance","restore passive")
	press("Advanced")
	press("Apply")
	press("HeroMira")
	_check(editor.id=="Mira" and editor.hero.bar==game.data.heroes.Mira.bar,"switch Build hero")
	press("HeroHero")
	press("RaiseStrength")
	press("RefundStrength")
	_check(hero.attributes.Strength==2,"shared ranks across Party tabs")

func win() -> bool:
	var arena = flow.page
	var boss: bool = (flow.game.data.site=="keep" and flow.game.data.mission=="main") or (flow.game.data.mission=="vault" and flow.game.data.wave==9)
	if arena.session.boss_finale != boss:
		printerr("FAIL boss classification ",arena.encounter.title)
		failed = true
	arena._process(100)
	print(arena.encounter.title," ",arena.battle.state.outcome," at tick ",arena.battle.state.tick)
	if arena.battle.state.outcome != "Victory":
		failed = true
		return false
	return true

func run() -> void:
	create_timer(60).timeout.connect(quit.bind(1))
	main = load("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	press("Story")
	flow = main.screen
	await capture("start")
	press("Warrior")
	await capture("village")
	var fresh: Dictionary = flow.game.data.duplicate(true)
	press("Cheats")
	press("RecruitAll")
	_check(flow.game.data.roster==["Hero","Mira","Rowan","Garrick"],"recruit all companions")
	_check(flow.page.canvas.get_node("RecruitAll").disabled,"recruit disabled when full")
	press("Village")
	press("Quest")
	_check("accepted" in flow.game.data.quests,"early recruitment preserves first quest")
	flow.game.data.cleared.append("road")
	flow.game.data.heroes.Mira.xp = 150
	press("Cheats")
	press("Village")
	press("Quest")
	_check("returned" in flow.game.data.quests and flow.game.data.heroes.Mira.xp==150 and flow.game.valid(flow.game.data),"reward preserves recruited Mira")
	flow.game.data = fresh
	press("Cheats")
	press("Village")
	press("Quest")
	press("Worldmap")
	await capture("map")
	press("Visitroad")
	await capture("road")
	press("Enter")
	if flow.page.walk_left > 0:
		printerr("FAIL the first fight should start immediately")
		failed = true
	for i in 4:
		if flow.page.get_node("BattleView/Arena").level.id != &"emerald_steppe":
			printerr("FAIL outdoor Windward Grasslands fight should use the Steppe")
			failed = true
		if flow.game.fight_index()!=i or not win():
			quit(1)
			return
		press("Skip")
		if i == 0:
			await capture("reward")
		var timed := flow.page.find_child("Continue",true,false) is ContinueButton
		if timed != (i<3):
			printerr("FAIL countdown must run until the final fight")
			failed = true
		press("Continue")
		if i < 3 and not flow.page.get_node("BattleView").walking:
			printerr("FAIL manual continuation skipped the walk")
			failed = true
	press("Quest")
	press("Trainer")
	await capture("trainer")
	var advanced := flow.page.find_child("heavy_blow",true,false) as Button
	if not advanced or not advanced.disabled or advanced.text != "Requires level 3":
		printerr("FAIL trainer must show locked Advanced skills")
		failed = true
	var scroll := flow.page.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
	scroll.scroll_vertical = 2000
	await capture("tiers")
	press("sweep")
	press("Party")
	_check(flow.page.party_tab=="Build","Party opens on Build")
	press("Skills")
	press("sweep")
	press("Attributes")
	press("Raise0")
	press("Raise1")
	press("Refund1")
	press("Raise0")
	if flow.game.build_for("Hero").remaining() != flow.game.Setup.TABLE.budgets[flow.game.level("Hero")-1]-6 or flow.game.build_for("Mira").remaining() != 13:
		printerr("FAIL attribute editor did not preserve per-hero budgets")
		failed = true
	await capture("attributes")
	await _build_tab()
	press("Skills")
	await capture("party")
	press("Menu")
	press("Story")
	flow = main.screen
	for key in ["wood","mine","keep"]:
		press("Worldmap")
		press("Visit"+key)
		await capture(key)
		press("Enter")
		if key == "keep":
			await capture("formation")
		for i in flow.game.Region.fight_count(key):
			if key == "wood":
				var arena = flow.page.get_node("BattleView/Arena")
				var levels := {"main":&"forest","ambush":&"moonveil_road","ridge":&"frostveil_pass"}
				_check(arena.level.id == levels[flow.game.data.mission],"Alderwood stage scenery")
			if flow.game.fight_index() != i:
				failed = true
			if not win():
				quit(1)
				return
			if key == "mine" and i == 0:
				var next = flow.page.find_child("Continue",true,false)
				if not next.is_processing() or not is_equal_approx(next.remaining,4.65):
					printerr("FAIL countdown must start with the victory screen")
					failed = true
				next.mouse_exited.emit()
				next._process(2.0)
				next.mouse_entered.emit()
				flow.page.get_node("Victory")._process(1.42)
				await capture("gains")
				press("Skip")
				next._process(10.0)
				if not is_equal_approx(next.remaining,2.65):
					printerr("FAIL hover and skipping rewards must preserve countdown progress")
					quit(1)
					return
				await capture("countdown")
				next.mouse_exited.emit()
				var prior = flow.page
				next._process(3.0)
				var view = flow.page.get_node("BattleView")
				if flow.page == prior or not view.walking or flow.page.battle.state.tick != 0:
					printerr("FAIL countdown did not start the walk")
					quit(1)
					return
				flow.page._process(1.5)
				await capture("walk")
				if not view.walking or flow.page.battle.state.tick != 0:
					printerr("FAIL combat advanced during the walk")
					quit(1)
					return
				flow.page._process(flow.page.walk_left + 0.1)
				if view.walking or flow.page.battle.state.tick != 6:
					printerr("FAIL combat did not start after the walk")
					quit(1)
					return
				continue
			if key == "mine" and i == 3:
				flow.page.get_node("Victory")._process(3.5)
				await capture("levels")
			press("Continue")
		if key == "wood":
			press("Quest")
	await capture("end")
	if "keep" not in flow.game.data.cleared:
		failed = true
	press("Worldmap")
	press("Visitroad")
	if flow.page.team != ["Hero"]:
		failed = true
	press("Enter")
	if flow.page.encounter.title != "Clear the road" or flow.game.fight_index()!=0:
		failed = true
	for i in 4:
		if not win():
			quit(1)
			return
		press("Continue")
	press("Worldmap")
	press("Visitvault")
	if flow.page.team != ["Hero","Mira"]:
		failed = true
	await capture("vault")
	press("Enter")
	if flow.page.get_node("BattleView/Arena").level.id != &"ruins":
		printerr("FAIL the Sunken Vault should retain its own arena")
		failed = true
	for i in 10:
		if flow.game.data.wave != i or not win():
			quit(1)
			return
		press("Continue")
	if not flow.game.completed("road","vault") or flow.game.data.site:
		failed = true
	if "--capture" in OS.get_cmdline_user_args():
		for hero in flow.game.data.heroes.values():
			hero.xp = flow.game.Progression.start_xp(20)-1
		press("Village")
		await capture("late")
	var gold: int = flow.game.data.gold
	var bar: Array = flow.game.data.heroes.Hero.bar.duplicate()
	press("Cheats")
	press("UnlockAllSkills")
	_check(flow.game.data.learned.size()==flow.game.rules.size(),"all skills learned")
	_check(flow.page.canvas.get_node("UnlockAllSkills").disabled,"unlock disabled once complete")
	_check(flow.game.data.heroes.Hero.bar==bar,"unlock preserves equipped skills")
	press("GainGold")
	press("GainGold")
	_check(flow.game.data.gold==gold+2000,"repeatable gold cheat")
	var cap: int = flow.game.Progression.TABLE.max_level
	for hero in flow.game.data.heroes.values():
		hero.xp = flow.game.Progression.start_xp(cap-2)+10
	flow.game.data.heroes.Hero.xp = flow.game.Progression.start_xp(cap)
	press("LevelUpAll")
	for id in flow.game.data.roster:
		var expected: int = flow.game.Progression.start_xp(cap) if id=="Hero" else flow.game.Progression.start_xp(cap-1)+10
		_check(flow.game.data.heroes[id].xp==expected,"level up preserves progress and respects cap for "+id)
	press("LevelUpAll")
	_check(flow.page.canvas.get_node("LevelUpAll").disabled,"level cheat disabled at cap")
	_check(flow.game.valid(flow.game.data),"cheats preserve valid campaign")
	print("Story region failed = ",failed)
	quit(int(failed))
