extends SubViewportContainer

const Definition = preload("res://combat/view/arena_definition.gd")
const Scenery = preload("res://combat/view/arena_scenery.gd")
const DEFAULT = preload("res://content/arenas/emerald_steppe.tres")
const Rank = ActorProfile.Rank
@export var layout: FormationProfile = preload("res://content/formation.tres")
const LEG := Scenery.GROUND_TRAVEL
const PITCH_SINE := .30
@onready var camera: Camera3D = $Stage/Camera
@onready var foreground: SubViewport = $Stage/Foreground
var near_camera: Camera3D
var sky := ShaderMaterial.new()
var floor_material := ShaderMaterial.new()
var level: Definition
var world: Scenery
# Coordinates used by formations, the sprite canvas and combat effects.
const FIELD := Vector2(1280,560)
const ORIGIN := Vector2(0,76)
var backdrop_size := QuadMesh.new()
var backdrop := MeshInstance3D.new()
var court_size := PlaneMesh.new()
var court := MeshInstance3D.new()
var margin := 0.
var vertical_margin := 0.
var zoom := 1.5
var distance := 0.0
var lights: Array[OmniLight3D] = []


func _ready() -> void:
	# A single shallow projection keeps the horizon stable between encounters.
	camera.rotation.x = -asin(PITCH_SINE)
	camera.position = Vector3(640,98,0) + camera.basis.z*2000
	# Two cameras share scenery, lights and projection. Only the near
	# geometry is composited after the 2D actors.
	near_camera = camera.duplicate() as Camera3D
	near_camera.cull_mask = Scenery.FOREGROUND
	camera.cull_mask &= ~Scenery.FOREGROUND
	foreground.add_child(near_camera)
	material = ShaderMaterial.new()
	backdrop_size.size = FIELD
	backdrop.mesh = backdrop_size
	backdrop.material_override = sky
	camera.add_child(backdrop)
	backdrop.position.z = -4000
	court.mesh = court_size
	court.material_override = floor_material
	$Stage.add_child(court)
	_fit_ground()


func _fit_ground() -> void:
	var back := level.ground_back_z if level else DEFAULT.ground_back_z
	var front := 650.0 + vertical_margin/PITCH_SINE
	court_size.size = Vector2(FIELD.x+2*margin+20,front-back)
	court.position = Vector3(FIELD.x*.5,0,(front+back)*.5)


func fit(bounds: Rect2) -> void:
	position = bounds.position
	$Stage.size = Vector2i(bounds.size)
	size = bounds.size
	foreground.size = $Stage.size
	zoom = minf(bounds.size.y/FIELD.y,bounds.size.x/FIELD.x)
	camera.size = bounds.size.y/zoom
	near_camera.size = camera.size
	vertical_margin = (camera.size-FIELD.y)*.5
	backdrop_size.size.y = camera.size
	var width := bounds.size.x/zoom
	margin = (width-FIELD.x)*.5
	backdrop_size.size.x = width
	_fit_ground()
	material.set_shader_parameter("field_height",camera.size)
	material.set_shader_parameter("field_width",width)
	sky.set_shader_parameter("field_height",camera.size)
	sky.set_shader_parameter("field_width",width)
	$Stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	foreground.render_target_update_mode = SubViewport.UPDATE_ONCE


func mount(definition: Definition) -> void:
	if not definition or not definition.scenery or not definition.sky or not definition.ground or not definition.lens:
		definition = DEFAULT
	if level == definition:
		return
	if world:
		$Stage.remove_child(world)
		world.queue_free()
	for source in lights:
		source.hide()
	level = definition
	_fit_ground()
	world = level.scenery.instantiate()
	$Stage.add_child(world)
	sky.shader = level.sky
	sky.set_shader_parameter("field_height",camera.size)
	sky.set_shader_parameter("field_width",FIELD.x+margin*2)
	floor_material.shader = level.ground
	material.shader = level.lens
	material.set_shader_parameter("field_height",camera.size)
	material.set_shader_parameter("field_width",FIELD.x+margin*2)
	world.mount()


func advance_to(stage: float) -> void:
	distance = stage*LEG
	var cycle := fposmod(distance,LEG)
	world.scroll(stage)
	sky.set_shader_parameter("drift",stage*level.sky_speed)
	floor_material.set_shader_parameter("travel",cycle)
	floor_material.set_shader_parameter("bank_offset",world.bank_offset)
	floor_material.set_shader_parameter("shore",world.horizon_offset)
	material.set_shader_parameter("travel",world.bank_offset)
	material.set_shader_parameter("shore",world.horizon_offset)


func illuminate(index: int, point: Vector2, foot: Vector2, tint: Color, radius: float, energy: float) -> void:
	if index == lights.size():
		var light := OmniLight3D.new()
		# Distances are in design pixels, not metres.
		light.omni_attenuation = 0.0
		light.shadow_enabled = false
		$Stage.add_child(light)
		lights.append(light)
	# Intersect the ray through the feet with the court. The light itself may
	# be at the tip of a weapon or part way through a projectile's arc.
	var pixel := (foot-ORIGIN+Vector2(margin,vertical_margin))*zoom
	var ray := camera.project_ray_normal(pixel)
	var origin := camera.project_ray_origin(pixel)
	var base := origin - ray * origin.y / ray.y
	var source := lights[index]
	source.position = base + Vector3(point.x-foot.x,maxf(18,(foot.y-point.y)/camera.basis.y.y),0)
	source.light_color = tint
	source.light_energy = energy
	source.omni_range = radius
	source.visible = true


func present(clock: float, count: int) -> void:
	for i in range(count, lights.size()):
		lights[i].visible = false
	sky.set_shader_parameter("clock", clock)
	floor_material.set_shader_parameter("clock", clock)
	world.present(clock)
	material.set_shader_parameter("clock", clock)
	# The battle clock drives the water, lamps and spells together. A paused
	# view keeps its last render without running a second animation clock.
	$Stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	foreground.render_target_update_mode = SubViewport.UPDATE_ONCE


func formation(state: BattleState) -> Array[Vector2]:
	var party := Array(layout.party_ranks).slice(0, state.party_size)
	while party.size() < state.party_size:
		party.append(Rank.MIDDLE)
	var result := side(party, false)
	var ranks := []
	for i in range(state.party_size, state.units.size()):
		var profile := state.units[i].definition.appearance
		ranks.append(profile.rank if profile else Rank.MIDDLE)
	result.append_array(side(ranks, true))
	return result


func side(ranks: Array, hostile: bool) -> Array[Vector2]:
	# Larger companies fill three depth slots per rank, front to back.
	if ranks.size() > 3:
		var grid: Array[Vector2] = []
		for i in ranks.size():
			var slot := i % 3
			var x := 730.0 + floori(i/3.)*204 + slot*16
			var ground := Vector3(x if hostile else 1280-x,0,-460+slot*465)
			var projected := camera.unproject_position(ground)
			grid.append((ORIGIN+projected/zoom-Vector2(margin,vertical_margin)).round())
		return grid
	# Keep roster indices stable. Pack ranks from the center outwards, with a
	# horizontal stagger wide enough for 174 px plates even in a full rank.
	var points: Array[Vector2] = []
	var spread := layout.triple_depth
	var spacing := layout.full_spacing if ranks.size() == 3 else layout.pair_spacing
	for i in ranks.size():
		var rank: int = ranks[i]
		var same := ranks.slice(0, i).count(rank)
		# Keep rear heroes in roster order from the left.
		var count := ranks.count(rank)
		var column := count-1-same if rank == Rank.BACK and count == 2 and not hostile else same
		for other in ranks:
			if other < rank:
				column += 1
		var x := 320.0 + (0.5 * (ranks.size()-1) - column) * spacing
		var z: float = (rank-1)*48.0
		if count == 3:
			z = spread[same]
		elif count == 2:
			z = layout.pair_depth[same]
		if ranks.size() == 1:
			z = 72
		var ground := Vector3(1280-x if hostile else x, 0, z)
		var projected := camera.unproject_position(ground)
		points.append((ORIGIN+projected/zoom-Vector2(margin,vertical_margin)).round())
	return points
