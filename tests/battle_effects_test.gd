extends SceneTree

const BASE = preload("res://content/encounters/mark_and_execute.tres")
const Setup = preload("res://party/party_setup.gd")
const Visual = preload("res://combat/view/skill_visual.gd")
var scene
var view
var field
var arena
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ",reason)


func _load(setup: Setup) -> void:
	scene.encounter = setup.snapshot()
	scene.restart()
	scene.set_speed(1)


func _advance_to(tick: int) -> void:
	var delta: int = tick-view.state.tick
	scene._process(float(delta)/BattleState.HZ/scene.speed)
	check(view.state.tick == tick, "reached tick %s" % tick)


func _count(items: Array, motif: StringName) -> int:
	var count := 0
	for item in items:
		if item.style and item.style.motif == motif:
			count += 1
	return count


func _check_lights() -> void:
	check(field.lit <= field.MAX_LIGHTS, "bounded spell lights")
	check(arena.lights.size() == field.lights.size(), "paired scene and sprite light pools")
	for i in arena.lights.size():
		var bulb: OmniLight3D = arena.lights[i]
		var sprite_light: PointLight2D = field.lights[i]
		check(bulb.visible == (i<field.lit) and sprite_light.visible == bulb.visible, "unused lights hidden")
		check(sprite_light.range_item_cull_mask == 2 and view.cards[0].actor.light_mask == 2, "light mask excludes HUD")
		if bulb.visible:
			var projection: Vector2 = arena.camera.unproject_position(bulb.position)+arena.position
			check(projection.distance_to(sprite_light.position+field.position)<.25, "3D and 2D spell positions match")


func _interruption() -> void:
	_load(Setup.new(BASE))
	_advance_to(30)
	check(_count(field.charges,&"eclipse") == 1 and field.lit >= 2,"night and protection cast")
	check(_count(field.shots,&"sight") == 1,"mark flies during cast")
	_check_lights()
	var clock: float = field.clock
	var point: Vector2 = field.shots[0].trail[0]
	scene._pause()
	scene._process(5.0)
	view.refresh(scene.battle.events)
	check(field.clock == clock and field.shots[0].trail[0] == point,"paused effect clock and projectile")
	scene._pause()
	scene.set_speed(2)
	_advance_to(120)
	check(_count(field.shots,&"shatter") == 1,"interrupt travels at 2x")
	_advance_to(128)
	check(_count(field.charges,&"eclipse") == 0 and _count(field.shots,&"shatter") == 0,"interrupted charge and spent shot removed")
	check(_count(field.pulses,&"shatter") == 1 and _count(field.pulses,&"eclipse") == 0,"no phantom Nightfall")
	view.refresh(scene.battle.events)
	check(_count(field.pulses,&"shatter") == 1,"redraw does not replay impact")
	_advance_to(172)
	check(_count(field.pulses,&"cross") == 1 and field.pulses.back().event.bonus > 0,"bonus on marked hit")
	_advance_to(239)
	check(_count(field.pulses,&"claw") == 1 and field.pulses.back().event.blocked > 0,"poison application and shielded hit share a burst")
	_advance_to(316)
	check(_count(field.pulses,&"spiral") == 1,"successful cleanse")
	_advance_to(454)
	check(_count(field.pulses,&"bloom") == 1,"heal resolves")
	scene._process(90)
	check(field.lit == 0 and field.pulses.is_empty() and field.shots.is_empty(),"completed battle has no frozen flashes")
	_check_lights()


func _light_comparison() -> void:
	# Read only the 3D target, with all canvas artwork excluded. Render both
	# versions at exactly the same tick to isolate lighting from water motion.
	var stage: SubViewport = arena.get_node("Stage")
	await process_frame
	await RenderingServer.frame_post_draw
	var lit := stage.get_texture().get_image()
	for light in arena.lights:
		light.visible = false
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var dark := stage.get_texture().get_image()
	var changed := 0
	var sky := 0
	for x in range(0,1280,4):
		for y in range(0,394,4):
			var gain := (lit.get_pixel(x,y)-dark.get_pixel(x,y)).v
			if gain > .075:
				if y >= 250 and x >= 640:
					changed += 1
				if y < 45 and x > 530 and x < 740:
					sky += 1
	check(changed > 120,"local light on wet paving")
	check(sky == 0,"no screen-wide light wash")
	print("3D ground samples brightened by spell lights = ",changed)
	field.refresh()


func _fireball() -> void:
	var setup := Setup.new(BASE)
	setup.encounter_index = 1
	setup.opening_focus = 1
	setup.set_secondary("Cleric","Sorcerer")
	setup.set_weapon("Cleric","Staff")
	setup.equip("Cleric",&"fireball",0)
	_load(setup)
	_advance_to(1)
	var due: int = view.state.units[2].action.due
	var barrage: ActiveAction = view.state.units[4].action
	check(barrage.target_ids == [1,2],"Barrage locks both rear slots")
	for c in field.charges:
		if c.warning:
			check(c.targets == [view.cards[1].anchor,view.cards[2].anchor],"markers match both recipients")
	_advance_to(due-10)
	check(_count(field.shots,&"flame") == 3 and field.lit >= 3,"one light per fireball in flight")
	_check_lights()
	_advance_to(due+2)
	check(_count(field.shots,&"flame") == 0 and _count(field.pulses,&"flame") == 3,"three impacts after the flight")
	_check_lights()
	if DisplayServer.get_name() != "headless":
		await _light_comparison()
	var count: int = arena.lights.size()
	scene.restart()
	check(field.lit == 0 and field.pulses.is_empty() and field.shots.is_empty(),"restart clears effects")
	_check_lights()
	_advance_to(due-10)
	check(arena.lights.size() == count,"reuses lights on restart")
	scene.restart()
	view.travel(.5,1.5)
	check(field.walking and field.charges.is_empty() and field.lit == 0 and view.state.tick == 0,"no cast during travel")
	view.travel(1,3)
	var before: float = field.clock
	_advance_to(1)
	check(is_equal_approx(field.clock,before+1.0/BattleState.HZ),"weather remains continuous as battle begins")


func _run() -> void:
	scene = load("res://app/battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	view = scene.get_node("BattleView")
	field = view.get_node("Field")
	arena = view.get_node("Arena")
	for file in DirAccess.get_files_at("res://content/skills"):
		if file.ends_with(".tres"):
			var skill: SkillDefinition = load("res://content/skills/"+file)
			check(Visual.STYLES.has(skill.id),skill.title+" has a visual preset")
	_interruption()
	await _fireball()
	scene.queue_free()
	await process_frame
	print("Effect checks = ",checks,", failures = ",failed)
	quit(1 if failed else 0)
