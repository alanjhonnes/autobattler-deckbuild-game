extends SceneTree

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://party/adventure.gd")
const Scene = preload("res://app/battle.tscn")
const Forest = preload("res://content/arenas/forest.tres")
const Station = preload("res://content/arenas/waystation.tres")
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
	scene.adventure = run_state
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
	check(scene.camp != null and scene.adventure.completed == 10,"camp after fight 10")
	check(arena.world == trees,"recap retains outgoing scenery")
	var saved: Dictionary = scene.adventure.serialize()
	scene._continue()
	check(arena.level == Station and view.walking and not trees.is_inside_tree(),"switch before walking")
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
	resumed.queue_free()


func _layouts() -> void:
	var scene = Scene.instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var arena = scene.get_node("BattleView/Arena")
	check(arena.level == Station and scene._arena_for(80) == null,"unassigned fights use waystation")
	_check_parallax(arena)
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
	_check_parallax(arena)
	_mushroom_lighting(scene,arena)
	variant.scenery = preload("res://content/arenas/template.tscn")
	scene.preview_arena = variant
	scene.restart()
	check(arena.world.layers.size() == 3,"empty template supports hand-placed layers")
	scene.queue_free()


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
	_layouts()
	await process_frame
	print("Arena failures = ",failed)
	quit(1 if failed else 0)
