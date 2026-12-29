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
			check(projection.distance_to(sprite_light.global_position)<.25, "3D and 2D spell positions match")


func _feedback() -> void:
	_load(Setup.new(BASE))
	var enemy = view.cards[3]
	scene._pause()
	scene._focus(3)
	check(enemy.focused and enemy.focus_time > 0.,"focus response while paused")
	scene._focus(3)
	check(not enemy.focused,"clear targeting brackets")
	scene._pause()
	var unit: CombatantState = enemy.unit
	var initial := unit.health
	unit.health -= 25
	enemy.refresh(view.state)
	check(enemy._trail_ratio() > unit.health_ratio(),"lost HP segment starts at previous value")
	enemy.popup_tick += .2*BattleState.HZ
	var midway: float = enemy._trail_ratio()
	check(midway < 1. and midway > unit.health_ratio(),"lost HP segment drains")
	unit.health -= 10
	enemy.refresh(view.state)
	check(enemy.hp_edge <= midway,"second hit does not restore the old trail")
	unit.health = initial
	enemy.refresh(view.state)
	check(enemy._trail_ratio()==1.,"healing clears the trail")
	enemy.cast_rect = Rect2(1,2,100,12)
	enemy.cast_activation_id = 17
	enemy.cast_fill = .5
	var interrupt := BattleEvent.new(0,1,3,"Test",BattleEvent.INTERRUPT)
	interrupt.detail = "Nightfall"
	interrupt.interrupted_id = 16
	enemy.react(interrupt)
	check(not enemy.broken_bar.has_area(),"unrelated bar remains intact")
	interrupt.interrupted_id = 17
	interrupt.detail = "Renamed"
	enemy.react(interrupt)
	check(enemy.broken_bar.size.x==50 and not enemy.cast_rect.has_area(),"shatter visible portion once")

func _status_feedback() -> void:
	_load(Setup.new(BASE))
	var ctx := EffectContext.new(0, view.state.units[0], view.state.units[3], null, scene.battle.events)
	var mark := preload("res://content/statuses/mark.tres")
	ctx.apply_status(mark)
	view.refresh(scene.battle.events)
	var pulses: int = field.pulses.size()
	ctx.apply_status(mark)
	view.refresh(scene.battle.events)
	var rejected: BattleEvent = view.history.back()
	check(not rejected.applied and view._description(rejected).contains("unchanged"), "duplicate Mark is logged as unchanged")
	check(field.pulses.size() == pulses and pulses == 1, "no success pulse for a rejected application")
	ctx.guard(2)
	ctx.guard(4)
	view.refresh(scene.battle.events)
	var refresh: BattleEvent = view.history.back()
	check(refresh.applied and refresh.refreshed and view._description(refresh).contains("refreshed"), "Guard refresh is distinct from application")

func _interruption() -> void:
	_load(Setup.new(BASE))
	_advance_to(30)
	check(_count(field.charges,&"eclipse") == 1 and field.lit >= 2,"night and protection cast")
	check(view.charge_progress > 0. and view.charge_player.bus == &"Combat","live spells build a charge")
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
	check(view.charge_progress < 0.,"interrupt ends the spell hum")
	check(_count(field.pulses,&"shatter") == 1 and _count(field.pulses,&"eclipse") == 0,"no phantom Nightfall")
	view.refresh(scene.battle.events)
	check(_count(field.pulses,&"shatter") == 1,"redraw does not replay impact")
	_advance_to(172)
	check(_count(field.pulses,&"cross") == 1 and field.pulses.back().event.bonus > 0,"bonus on marked hit")
	_advance_to(239)
	check(_count(field.pulses,&"claw") == 1 and field.pulses.back().event.blocked > 0,"poison application and shielded hit share a burst")
	_advance_to(316)
	check(_count(field.pulses,&"spiral") == 1,"successful cleanse")
	# Trigger healing independently of the front hero's armor and incoming damage.
	view.state.units[0].health -= 30
	for tick in range(317, 500):
		_advance_to(tick)
		if _count(field.pulses,&"bloom"): break
	check(_count(field.pulses,&"bloom") == 1,"heal resolves")
	scene._process(90)
	check(field.lit == 0 and field.pulses.is_empty() and field.shots.is_empty(),"completed battle has no frozen flashes")
	_check_lights()


func _light_pair(sources: Array) -> Array[Image]:
	# Read only the 3D target, with all canvas artwork excluded. Render both
	# versions at exactly the same tick to isolate lighting from water motion.
	var stage: SubViewport = arena.get_node("Stage")
	await process_frame
	await RenderingServer.frame_post_draw
	var lit := stage.get_texture().get_image()
	var enabled := sources.filter(func(node): return node.visible)
	for light in enabled:
		light.hide()
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	var dark := stage.get_texture().get_image()
	for light in enabled:
		light.show()
	field.refresh()
	return [lit,dark]


func _light_comparison() -> void:
	var pair := await _light_pair(arena.lights)
	var lit := pair[0]
	var dark := pair[1]
	var changed := 0
	var sky := 0
	for x in range(0,1280,4):
		for y in range(0,int(arena.FIELD.y),4):
			var pixel := Vector2i(Vector2(x+arena.margin,y)*arena.zoom)
			var gain := (lit.get_pixelv(pixel)-dark.get_pixelv(pixel)).v
			if gain > .075:
				if y >= 250 and x >= 640:
					changed += 1
				if y < 45 and x > 530 and x < 740:
					sky += 1
	check(changed > 120,"local light on "+str(arena.level.id)+" ground")
	check(sky == 0,"no screen-wide light wash")
	print("3D ground samples brightened by spell lights = ",changed)


func _mushroom_comparison() -> void:
	scene.restart()
	var pair := await _light_pair(arena.world.clusters)
	var cyan := 0
	var amber := 0
	var path := 0
	for x in range(0,1280,4):
		for y in range(136,int(arena.FIELD.y),4):
			var pixel := Vector2i(Vector2(x+arena.margin,y)*arena.zoom)
			var gain := pair[0].get_pixelv(pixel)-pair[1].get_pixelv(pixel)
			if gain.b-gain.r > .075:
				cyan += 1
			if gain.r-gain.b > .075:
				amber += 1
			# Sample the open path just inside the far row, clear of the mushrooms.
			if y >= 241 and y < 281 and gain.v > .06:
				path += 1
	print("Mushroom lighting samples, cyan / amber / path = ",cyan," / ",amber," / ",path)
	check(cyan > 30 and amber > 30,"both mushroom colors illuminate scenery")
	check(path > 30,"light spills across the path")


func _foreground() -> void:
	var overlay: TextureRect = field.get_node("Foreground")
	check(overlay.get_index()>field.get_node("Actors").get_index() and overlay.get_index()<field.get_node("Bursts").get_index(),"near props sit between actors and bursts")
	check(overlay.texture == arena.foreground.get_texture(),"overlay uses the active foreground camera")
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := overlay.texture.get_image()
	var covered := 0
	var clear := 0
	for x in range(0,image.get_width(),4):
		for y in range(0,image.get_height(),4):
			var alpha := image.get_pixel(x,y).a
			if alpha>.9 and y>=280*arena.zoom:
				covered += 1
			if alpha<.01 and y<250*arena.zoom:
				clear += 1
	check(covered>50 and clear>19000,"opaque near props and transparent field on "+str(arena.level.id))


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
	check(view.charge_progress > .5,"charge builds before fireball")
	var audio = root.get_node("Feedback")
	audio.last.erase("cast")
	var heard := []
	var listen := func(key): heard.append(key)
	audio.played.connect(listen)
	check(_count(field.shots,&"flame") == 3 and field.lit >= 3,"one light per fireball in flight")
	_check_lights()
	_advance_to(due+2)
	audio.played.disconnect(listen)
	check(heard.count("cast")==1 and not heard.has("heavy"),"one spell release across three targets")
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
	await _foreground()
	check(field.walking and field.charges.is_empty() and field.lit == 0 and view.state.tick == 0,"no cast during travel")
	view.travel(1,3)
	var before: float = field.clock
	_advance_to(1)
	check(is_equal_approx(field.clock,before+1.0/BattleState.HZ),"weather remains continuous as battle begins")


func _primary_party() -> void:
	var setup := Setup.new(BASE)
	for i in 3:
		setup.set_primary(setup.formation[i],["Paladin","Sorcerer","Warlock"][i])
	setup.unequip(&"mark")
	setup.encounter_index = 3
	_load(setup)
	view.state.units[2].health -= 45
	_advance_to(1)
	for i in 3:
		var actor = view.cards[i].actor
		check(actor.profile == setup.roster[setup.formation[i]].appearance,"new primary sprite")
		check(actor.weapon == setup.builds[setup.formation[i]].primary.default_weapon,"primary weapon displayed")
	_advance_to(75)
	check(_count(field.pulses,&"barrier") == 3,"barrier reaches all allies")
	check(field.lit >= 3,"barrier lights the battlefield")
	_check_lights()
	for i in 3:
		var hero := setup.formation[i]
		setup.set_secondary(hero,["Warrior","Ranger","Cleric"][i])
		setup.set_weapon(hero,setup.builds[hero].secondary.default_weapon.id)
	_load(setup)
	for i in 3:
		var actor = view.cards[i].actor
		check(actor.weapon == setup.builds[setup.formation[i]].secondary.default_weapon and actor.weapon_tip().is_finite(),"secondary weapon anchor")


func _revival() -> void:
	_load(Setup.new(BASE))
	var state: BattleState = view.state
	state.units[0].health = 0
	state.units[1].health = 1
	scene.battle.events.append(BattleEvent.new(0,state.party_size,0,"",BattleEvent.DEFEAT))
	view.refresh(scene.battle.events)
	check(field.lit == 1 and field.lights[0].color == field.SOUL,"fallen hero emits soul light")
	await process_frame
	state.outcome = "Victory"
	scene.session = preload("res://app/expedition_session.gd").new(preload("res://expedition/party.gd").new())
	scene.route.assign([scene.encounter,scene.encounter])
	scene.stage = 1
	scene._load_stage()
	view.travel(.2,.6)
	check(field.reviving == [view.cards[0]],"only the fallen hero revives at the health floor")
	check(field.lit == 1 and field.lights[0].position == view.cards[0].actor.chest()+field.get_node("Actors").position,"return light follows walking hero")
	await process_frame
	view.travel(1.,3.)
	check(field.reviving.is_empty() and field.lit == 0,"revival fades before combat")


func _impact_frames() -> void:
	# Isolate the foreground from the moving arena and character animations.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(384,384)
	viewport.transparent_bg = true
	root.add_child(viewport)
	var canvas := preload("res://combat/view/effect_canvas.gd").new()
	viewport.add_child(canvas)
	canvas.runtime = VisualEffectRuntime.new()
	canvas.runtime.budget = VisualEffectBudget.new()
	var ctx := VisualEffectContext.new()
	ctx.phase = VisualEffectContext.Phase.CONTACT
	ctx.point = Vector2(192,192)
	ctx.elapsed = 5
	ctx.key = 33
	canvas.draw.connect(func(): canvas.paint(ctx,VisualComponent.Layer.FOREGROUND))
	var silhouettes := {}
	for skill: SkillDefinition in preload("res://content/catalog.tres").skills:
		var id := String(skill.id)
		# Replenishing Strike retains its weapon, with a signature caster cue.
		var style := skill.visual
		if id == "replenishing_strike": style = preload("res://content/vfx/replenishing_strike.tres")
		ctx.colors(style)
		ctx.profile = style.impact
		ctx.duration = BattleState.ticks(ctx.profile.seconds)
		var reference: Image
		for cap in [64,64,0]:
			if not cap: ctx.tint = Color.WHITE
			canvas.runtime.budget.particles = cap
			canvas.runtime.begin(0,1)
			canvas.queue_redraw()
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := viewport.get_texture().get_image()
			check(frame.get_used_rect().size.x > 32,id+" keeps a visible primary shape")
			if not reference:
				reference = frame
			elif cap:
				check(frame.get_data() == reference.get_data(),id+" repeats the same paused frame")
			else:
				if ctx.profile.components.any(func(part): return part is SparkEffect):
					check(canvas.runtime.suppressed > 0 and canvas.runtime.particles == 0,id+" drops optional particles")
				frame.convert(Image.FORMAT_LA8)
				var signature := hash(frame.get_data())
				check(not silhouettes.has(signature),id+" has distinct geometry from "+str(silhouettes.get(signature,"other skills")))
				silhouettes[signature] = id
	viewport.queue_free()


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		await _impact_frames()
	scene = load("res://app/battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	view = scene.get_node("BattleView")
	field = view.get_node("Field")
	arena = view.get_node("Arena")
	for file in DirAccess.get_files_at("res://content/skills"):
		if file.ends_with(".tres"):
			var skill: SkillDefinition = load("res://content/skills/"+file)
			check(skill.visual != null,skill.title+" has a visual preset")
	_feedback()
	_status_feedback()
	_interruption()
	await _fireball()
	scene.preview_arena = preload("res://content/arenas/waystation.tres")
	_interruption()
	await _fireball()
	scene.preview_arena = preload("res://content/arenas/forest.tres")
	_interruption()
	await _fireball()
	if DisplayServer.get_name() != "headless":
		await _mushroom_comparison()
	_primary_party()
	scene.preview_arena = null
	_primary_party()
	await _revival()
	# Drain the last audio mix before the SceneTree exits on a fast renderer.
	view.feedback.begin_preview()
	view.charge_player.stop()
	scene.queue_free()
	await process_frame
	await create_timer(.12).timeout
	print("Effect checks = ",checks,", failures = ",failed)
	quit(1 if failed else 0)
