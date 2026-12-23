extends SubViewportContainer

const Scenery = preload("res://combat/view/waystation_scenery.gd")
const SKY = preload("res://combat/view/waystation_sky.gdshader")
const FLOOR = preload("res://combat/view/waystation_floor.gdshader")
const LIGHT = preload("res://combat/view/waystation_light.gdshader")
enum Rank { FRONT, MIDDLE, BACK }
const LEG := 1280.0
@onready var camera: Camera3D = $Stage/Camera
var sky := ShaderMaterial.new()
var floor_material := ShaderMaterial.new()
var props: ShaderMaterial
var scenery: Node3D
var horizon: Node3D
var lights: Array[OmniLight3D] = []


func _ready() -> void:
	# One world unit spans one design pixel horizontally. Depth projects at 1:4.
	camera.rotation.x = -asin(0.25)
	camera.position = Vector3(640, 123, 0) + camera.basis.z * 2000
	material = ShaderMaterial.new()
	material.shader = LIGHT
	var backdrop := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2($Stage.size)
	backdrop.mesh = quad
	sky.shader = SKY
	backdrop.material_override = sky
	camera.add_child(backdrop)
	backdrop.position.z = -4000
	var court := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1300, 1024)
	court.mesh = plane
	floor_material.shader = FLOOR
	court.material_override = floor_material
	$Stage.add_child(court)
	court.position = Vector3(640,0,-176)
	var builder := Scenery.new()
	horizon = builder.build_shore()
	scenery = builder.build_quay()
	props = builder.material
	$Stage.add_child(horizon)
	$Stage.add_child(scenery)
	advance_to(0)


func advance_to(stage: float) -> void:
	# The stone posts return to the edges at each stop.
	var distance := fposmod(stage, 1.0) * LEG
	scenery.position.x = -distance
	horizon.position.x = -fposmod(stage * 160.0, 1280.0)
	sky.set_shader_parameter("drift",stage*72.0)
	floor_material.set_shader_parameter("travel", distance)
	material.set_shader_parameter("travel", distance)
	material.set_shader_parameter("shore",-horizon.position.x)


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
	var pixel := (foot-position) * Vector2($Stage.size) / size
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
	props.set_shader_parameter("clock", clock)
	material.set_shader_parameter("clock", clock)
	# The battle clock drives the water, lamps and spells together. A paused
	# view keeps its last render without running a second animation clock.
	$Stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func formation(state: BattleState) -> Array[Vector2]:
	var party := [Rank.FRONT, Rank.BACK, Rank.BACK].slice(0, state.party_size)
	var result := side(party, false)
	var ranks := []
	for i in range(state.party_size, state.units.size()):
		match state.units[i].definition.title:
			"Burrower", "Escort": ranks.append(Rank.FRONT)
			"Bombardier": ranks.append(Rank.BACK)
			_: ranks.append(Rank.MIDDLE)
	result.append_array(side(ranks, true))
	return result


func side(ranks: Array, hostile: bool) -> Array[Vector2]:
	# Keep roster indices stable. Pack ranks from the center outwards, with a
	# horizontal stagger wide enough for 174 px plates even in a full rank.
	var points: Array[Vector2] = []
	var spread := [0, -132, 140]
	var spacing := 204.0 if ranks.size() == 3 else 238.0
	for i in ranks.size():
		var rank: int = ranks[i]
		var same := ranks.slice(0, i).count(rank)
		# The first rear hero also owns the leftmost HUD card.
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
			z = -124 if same == 0 else 128
		if ranks.size() == 1:
			z = 72
		var ground := Vector3(1280-x if hostile else x, 0, z)
		var projected := camera.unproject_position(ground)
		points.append((position + projected * size / Vector2($Stage.size)).round())
	return points
