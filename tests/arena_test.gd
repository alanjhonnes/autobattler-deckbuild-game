extends SceneTree

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://party/adventure.gd")
const Scene = preload("res://app/battle.tscn")
const Forest = preload("res://content/arenas/forest.tres")
const Station = preload("res://content/arenas/waystation.tres")
const Steppe = preload("res://content/arenas/emerald_steppe.tres")
const Base = preload("res://content/encounters/mark_and_execute.tres")
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		failed += 1
		printerr("FAIL ",label)


func _resume(setup: Setup, data: Dictionary):
	var run_state := Run.new(setup)
	check(run_state.restore(data),"valid save")
	var scene = Scene.instantiate()
	scene.session = preload("res://app/adventure_session.gd").new(run_state)
	root.add_child(scene)
	scene.set_process(false)
	return scene


func _boundary() -> void:
	var setup := Setup.new(Base)
	setup.encounter_index = 1
	var run_state := Run.new(setup)
	for i in 9:
		var state := BattleState.new(run_state.current())
		state.outcome = "Victory"
		run_state.resolve(i,state)
	var scene = _resume(setup,run_state.serialize())
	var view = scene.get_node("BattleView")
	var arena = view.get_node("Arena")
	check(scene.stage == 9 and arena.level == Forest,"fight 10 resumes under the World Tree")
	check(not view.cards[0].actor.on_water,"forest has dry ground")
	var trees = arena.world
	for unit in view.state.units:
		if unit.hostile:
			unit.health = 1
	scene._process(60)
	check(scene.camp != null and scene.session.run.completed == 10,"camp after fight 10")
	check(arena.world == trees,"recap retains outgoing scenery")
	var saved: Dictionary = scene.session.run.serialize()
	scene._continue()
	check(arena.level == Station and view.walking and not trees.is_inside_tree(),"switch before walking")
	check(is_equal_approx(arena.court.position.z-arena.court_size.size.y*.5,Station.ground_back_z),"restore river edge after leaving forest")
	check(view.state.tick == 0 and view.cards[0].actor.on_water,"wet ground restored")
	check(view.get_node("Field").lit == 0,"no outgoing lights")
	scene._process(3.2)
	check(scene.stage == 10 and view.state.tick == 12,"fight 11 begins after travel")
	scene.restart()
	check(arena.level == Forest and scene.stage == 0,"forest on restart with alternate opener")
	trees = arena.world
	scene._process(1)
	scene._load_stage()
	check(arena.world == trees,"reuse active forest")
	scene.queue_free()
	var resumed = _resume(setup,saved)
	check(resumed.camp != null and resumed.get_node("BattleView/Arena").level == Station,"camp save restores destination")
	resumed._continue()
	check(resumed.get_node("BattleView/Arena").level == Station,"continue from restored camp")
	var second_leg: Run = resumed.session.run
	for i in range(10,20):
		var state := BattleState.new(second_leg.current())
		state.outcome = "Victory"
		second_leg.resolve(i,state)
	resumed.queue_free()
	var steppe = _resume(setup,second_leg.serialize())
	var field = steppe.get_node("BattleView")
	check(steppe.camp != null and field.get_node("Arena").level == Steppe,"second camp restores the Steppe")
	steppe._continue()
	check(steppe.stage == 20 and field.walking and not field.cards[0].actor.on_water,"walk onto dry ground before fight 21")
	steppe.queue_free()


func _layouts() -> void:
	var scene = Scene.instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var arena = scene.get_node("BattleView/Arena")
	check(arena.level == Steppe,"standalone battles start on the Emerald Steppe")
	check(not scene.get_node("BattleView").cards[0].actor.on_water,"dry grass under the party")
	check(scene._arena_for(20) == Station and scene._arena_for(21) == null,"Waystation ends at the second camp")
	check(scene._arena_for(80) == null,"last unassigned fight uses the default")
	_check_parallax(arena)
	var meadow = arena.world
	var oak = meadow.get_node("Oak")
	var wide_field := 2560./1.5
	check(oak.repeat_width > wide_field+250.,"one oak across the widest preview including crown overhang")
	check(is_equal_approx(oak.get_child(1).position.x,-oak.repeat_width),"landmarks repeat at their own spacing")
	arena.advance_to(20)
	check(is_zero_approx(oak.position.x),"oak returns to the opening composition after the second camp")
	if DisplayServer.get_name() != "headless":
		arena.present(1.,0)
		await process_frame
		await RenderingServer.frame_post_draw
		var flowers: Rect2i = arena.foreground.get_texture().get_image().get_used_rect()
		var front: Vector2 = arena.camera.unproject_position(Vector3(640,0,465))
		check(flowers.has_area() and flowers.position.y > front.y,"wildflowers frame the field below the front rank")
	scene._process(.25)
	scene._pause()
	var breeze: float = meadow.surfaces[0].get_shader_parameter("clock")
	scene._process(1.)
	check(breeze>0. and is_equal_approx(meadow.surfaces[0].get_shader_parameter("clock"),breeze),"pause holds the meadow breeze")
	scene._pause()
	scene._process(.25)
	check(meadow.surfaces[0].get_shader_parameter("clock")>breeze,"grass moves again after resuming")
	scene.restart()
	check(arena.world == meadow,"restart reuses the same meadow")
	scene.preview_arena = Station
	scene.restart()
	check(arena.level == Station and not meadow.is_inside_tree(),"explicit arena overrides the default")
	var shore = arena.world.layers[0]
	var pines = arena.world.layers[1]
	var shore_bounds: AABB = shore.get_child(0).get_aabb()
	var pine_bounds: AABB = pines.get_child(0).get_aabb()
	check(shore_bounds.end.z+shore.position.z < Station.ground_back_z,"bridge and castle behind water")
	check(pine_bounds.position.z+pines.position.z > Station.ground_back_z,"trees in front of waterline")
	var quay_bounds: AABB = arena.world.bank.get_child(0).get_aabb()
	var rock_front: float = pine_bounds.end.z+pines.position.z
	check(rock_front < arena.world.bank.position.z-296.,"pine rocks stay behind the paving")
	check(rock_front < arena.world.bank.position.z+quay_bounds.position.z,"pine rocks stay behind the entire quay during travel")
	_check_parallax(arena)
	if DisplayServer.get_name() != "headless":
		await _wet_paving(arena)
	scene.preview_arena = preload("res://content/arenas/moonveil_road.tres")
	scene.restart()
	_check_parallax(arena)
	check(arena.world.layers.size() == 5,"Moonveil has two pine rows, trunks, roadside and foreground")
	check(arena.world.layers.back().foreground,"Moonveil ferns render in front of actors")
	var grove := arena.world.layers[2].get_child(0) as MeshInstance3D
	check((grove.transform * grove.get_aabb()).end.z < arena.level.ground_back_z,
			"Moonveil roots stay behind the road and bushes")
	arena.advance_to(1.)
	check(-arena.world.layers[2].position.x > 0.,"Moonveil trees continue past the road wrap")
	scene._process(.25)
	scene._pause()
	var mist_clock: float = arena.world.atmosphere[0].get_shader_parameter("clock")
	scene._process(.5)
	for air in arena.world.atmosphere:
		check(is_equal_approx(air.get_shader_parameter("stage"),1.),"Mist follows unwrapped travel")
		check(is_equal_approx(air.get_shader_parameter("clock"),mist_clock),"Pause holds mist and moonbeams")
	scene._pause()
	scene._process(.25)
	check(arena.world.atmosphere[0].get_shader_parameter("clock") > mist_clock,"Mist resumes with combat")
	scene.preview_arena = preload("res://content/arenas/frostveil_pass.tres")
	scene.restart()
	_check_parallax(arena)
	check(arena.world.layers.size() == 5 and arena.world.layers.back().foreground,"Frostveil scenery and near snow")
	var cliffs := arena.world.layers[2].get_child(0) as MeshInstance3D
	check(cliffs.get_aabb().end.z < arena.level.ground_back_z,"Frostveil cliff stays behind the trail")
	var drift := arena.world.bank.get_node("Roadside drift") as MeshInstance3D
	check(drift.material_override.shader == arena.level.ground and drift.material_override.get_shader_parameter("roadside"),
			"Frostveil drifts use the road snow and lighting")
	check(drift.get_aabb().position.y < 0. and drift.get_aabb().end.y > 0.,
			"Frostveil snowbanks taper into the road")
	var fog_depth := INF
	for title in ["Summit clouds","Ravine mist","Cliff wisps"]:
		var fog := arena.world.get_node(title) as MeshInstance3D
		var depth := -fog.position.z
		check(depth < fog_depth and depth > -arena.level.ground_back_z,"Fog layers recede behind the road")
		fog_depth = depth
	arena.advance_to(2.5)
	arena.present(3.,0)
	for surface in arena.world.surfaces:
		check(is_equal_approx(surface.get_shader_parameter("stage"),2.5),"Frostveil lighting follows travel")
		check(is_equal_approx(surface.get_shader_parameter("clock"),3.),"Frostveil uses the combat clock")
	scene.preview_arena = preload("res://content/arenas/crimson.tres")
	scene.restart()
	var lamp: OmniLight3D = arena.world.lamps[0]
	arena.present(.2,0)
	var energy := lamp.light_energy
	arena.present(.6,0)
	check(not is_equal_approx(energy,lamp.light_energy),"battlefield fire flickers")
	arena.advance_to(.5)
	arena.present(.2,0)
	check(is_equal_approx(lamp.light_energy,energy),"fire follows battle time independently of travel")
	check(is_equal_approx(arena.world.bank_offset,165.),"fire tracks the siege equipment")
	for other in arena.world.lamps:
		if is_equal_approx(absf(other.position.x-lamp.position.x),arena.LEG):
			check(is_equal_approx(other.light_energy,energy),"fire flicker continues across the travel seam")
	scene.preview_arena = preload("res://content/arenas/ruins.tres")
	scene.restart()
	check(arena.level.id == &"ruins" and scene.get_node("BattleView").cards[0].actor.on_water,"wet Sanctuary terrace")
	for stage: float in [.5,1.,1.5,2.]:
		arena.advance_to(stage)
		var pillars: float = -arena.world.bank.position.x
		check(pillars > arena.world.horizon_offset and pillars < arena.distance*.1,"Sanctuary columns stay across the water")
		check(is_equal_approx(pillars,stage*96.),"columns continue smoothly through terrace wraps")
		check(is_equal_approx(arena.floor_material.get_shader_parameter("travel"),fposmod(arena.distance,arena.LEG)),"terrace scrolls independently")
	var variant := Forest.duplicate()
	var layout := Forest.scenery.instantiate()
	layout.detail_seed += 1
	var marker: Marker3D = layout.get_node("Mushrooms/Mushrooms1")
	var original := marker.position.x
	marker.position.x += 44
	var packed := PackedScene.new()
	check(packed.pack(layout) == OK,"repack alternate layout")
	layout.free()
	variant.scenery = packed
	scene.preview_arena = variant
	scene.restart()
	check(arena.world.detail_seed == 439 and absf(arena.world.clusters[0].cap.x-(original+44)) <= 5,"alternate layout uses moved marker")
	scene.preview_arena = Forest
	scene.restart()
	check(absf(arena.world.clusters[0].cap.x-original) <= 5,"template unchanged")
	var back: float = arena.court.position.z-arena.court_size.size.y*.5
	for i in 2:
		var trees = arena.world.layers[i]
		var bounds: AABB = trees.get_child(0).get_aabb()
		check(bounds.position.z+trees.position.z > back,"floor extends behind trees")
		check(bounds.position.y+trees.position.y < 0.,"roots descend into soil")
		for cluster in arena.world.clusters:
			if cluster.bank == arena.world.bank:
				var cap_back: float = cluster.cap.z+cluster.bank.position.z-cluster.radius
				check(bounds.end.z+trees.position.z < cap_back,"tree roots stay behind the mushroom bank during travel")
	_check_parallax(arena)
	_mushroom_lighting(scene,arena)
	variant.scenery = preload("res://content/arenas/template.tscn")
	scene.preview_arena = variant
	scene.restart()
	check(arena.world.layers.size() == 3,"empty template supports hand-placed layers")
	scene.queue_free()


func _wet_paving(arena) -> void:
	# Freeze the shimmer and compare the same stones before and after travel.
	var stage: SubViewport = arena.get_node("Stage")
	var shift := roundi(160.0*arena.zoom)
	var frames: Array[Image] = []
	for distance in [0,shift]:
		arena.advance_to(distance/(arena.zoom*arena.LEG))
		arena.present(1.0,0)
		await process_frame
		await RenderingServer.frame_post_draw
		frames.append(stage.get_texture().get_image())
	var drift := 0.
	var contrast := 0.
	for y in range(290,470,4):
		for x in range(320,1000,4):
			var p := Vector2i(Vector2(x+arena.margin,y+arena.vertical_margin)*arena.zoom)
			var original := frames[0].get_pixelv(p).v
			drift += absf(original-frames[1].get_pixel(p.x-shift,p.y).v)
			contrast += absf(original-frames[1].get_pixelv(p).v)
	check(contrast > 1. and drift < contrast*.05,"wet highlights travel with the stones")
	arena.advance_to(0)


func _check_parallax(arena) -> void:
	var world = arena.world
	var camera: Transform3D = arena.camera.transform
	arena.advance_to(.5)
	var previous: float = arena.sky.get_shader_parameter("drift")
	check(previous < 6,"distant sky barely moves during a walk")
	for layer in world.layers:
		var displacement: float = -layer.position.x
		check(displacement > previous,"nearer layers move faster")
		previous = displacement
	check(world.horizon_offset < arena.distance*.04,"distant scenery stays near the horizon")
	check(is_equal_approx(world.bank_offset,arena.distance) and previous > arena.distance,"props match ground while foreground moves faster")
	check(arena.camera.transform.is_equal_approx(camera),"parallax leaves the camera fixed")
	for stage in [.125,.5,.875,.999,1.,1.001,10.25,79.]:
		arena.advance_to(stage)
		var ground: float = arena.floor_material.get_shader_parameter("travel")
		check(is_equal_approx(-world.bank.position.x,ground),"ground props stay anchored across travel and wrapping")
		check(is_equal_approx(arena.material.get_shader_parameter("travel"),ground),"lamp glow tracks the ground")
		check(is_equal_approx(world.bank_offset,-world.bank.position.x),"bank offset follows the mesh")
		check(is_equal_approx(arena.floor_material.get_shader_parameter("bank_offset"),world.bank_offset),"reflections follow the bank")
		check(is_equal_approx(arena.material.get_shader_parameter("shore"),world.horizon_offset),"horizon effects stay aligned")
		if arena.level == Station:
			check(is_equal_approx(arena.floor_material.get_shader_parameter("shore"),world.horizon_offset),"bridge reflection tracks distant shore")
	arena.advance_to(0)


func _mushroom_lighting(scene,arena) -> void:
	var cluster = arena.world.clusters[0]
	var initial: float = cluster.lamp.light_energy
	scene._pause()
	scene._process(.6)
	check(is_equal_approx(cluster.lamp.light_energy,initial),"pause freezes mushroom glow")
	scene._pause()
	scene._process(.6)
	check(not is_equal_approx(cluster.lamp.light_energy,initial),"mushroom pulses with the battle clock")
	for x: float in [8.,-8.,640.]:
		var speed: float = arena.world.speeds[arena.world.layers.find(cluster.bank)]
		arena.advance_to((cluster.cap.x-x)/speed)
		arena.present(1.2,0)
		check(is_equal_approx(cluster.lamp.global_position.x,fposmod(x,1280.)),"light stays under the cap")
		if x == 640.:
			check(not cluster.repeat.visible,"no duplicate light inside the frame")
		else:
			check(cluster.repeat.visible,"light wraps across the edge")
			check(is_equal_approx(cluster.repeat.global_position.x,x+1280. if x>0 else x),"light on the opposite edge")
			check(cluster.lamp.light_energy == cluster.repeat.light_energy,"halves pulse together")


func _run() -> void:
	_boundary()
	await process_frame
	await _layouts()
	await process_frame
	print("Arena failures = ",failed)
	quit(1 if failed else 0)
