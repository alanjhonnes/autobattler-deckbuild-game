extends Node3D

const World = preload("res://expedition/world.gd")
const LOW := [Color("255849"),Color("763a29"),Color("334262")]
const HIGH := [Color("85b560"),Color("e18b48"),Color("819ed1")]
var world: World
var mesh := SurfaceTool.new()
var camera := Camera3D.new()
var focus := Vector2.ZERO
var zoom := 1.0
var fraction: float
var noise := FastNoiseLite.new()

func build(map: World, threat: int) -> void:
	world = map
	fraction = float(threat)/map.limit
	noise.seed = map.world_seed
	noise.frequency = 0.48
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("09182a")
	add_child(env)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	orient()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_land()
	_props()
	_castle()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := MeshInstance3D.new()
	batch.mesh = mesh.commit()
	batch.material_override = mat
	add_child(batch)

func orient() -> void:
	camera.size = 68.0 / zoom
	camera.position = Vector3(focus.x,87,focus.y+42)
	camera.rotation.x = -atan2(87,42)

func screen(p: Vector2) -> Vector2:
	var pos := _point(p)
	pos.y = maxf(pos.y,1.25)
	return camera.unproject_position(pos)

func _point(p: Vector2) -> Vector3:
	return Vector3(p.x,world.elevation(p),p.y)

func _tri(a: Vector3,b: Vector3,c: Vector3, color: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y < 0:
		normal = -normal
	var tint := 0.63+0.45*normal.dot(Vector3(-0.6,0.71,-0.38))
	mesh.set_color(Color(color.r*tint,color.g*tint,color.b*tint).srgb_to_linear())
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)

func _tint(p: Vector2, h: float) -> Color:
	var region := world.biome(p)
	var value := clampf(h*0.17 + 0.23 + noise.get_noise_2dv(p)*0.32,0.0,1.0)
	var color: Color = LOW[region].lerp(HIGH[region],value)
	if h > 3.1:
		color = color.lerp(Color("c5bbb0"),minf((h-3.1)*0.35,1))
	if h < 0.68:
		color = Color("daa56b")
	var edge := world.arrival(p)-fraction
	if edge < 0.065:
		var cloud := Color("331944").lerp(Color("a74178"),value)
		if absf(edge)<0.018:
			cloud = Color("e27eb0")
		color = cloud.lerp(color,smoothstep(0.008,0.065,edge))
	return color

func _land() -> void:
	var previous: Array[Vector3] = []
	for z in range(-58,59):
		var row: Array[Vector3] = []
		for x in range(-58,59):
			var p := Vector2(x,z)*0.68
			var v := _point(p)
			row.append(v)
			if previous.is_empty() or x == -58:
				continue
			var a := previous[x+57]
			var b := previous[x+58]
			var c := row[x+57]
			var shade := _tint(p,(v.y+a.y+b.y+c.y)*0.25)
			_tri(a,b,c,shade)
			_tri(c,b,v,shade)
		previous = row
	# The ocean sits below the cut shoreline.
	_tri(Vector3(-100,0,-100),Vector3(100,0,-100),Vector3(-100,0,100),Color("163550"))
	_tri(Vector3(100,0,100),Vector3(100,0,-100),Vector3(-100,0,100),Color("163550"))
	for side in [0.0,PI]:
		var last := Vector3.ZERO
		for i in 161:
			var r := 3.8 + i*0.21
			var angle: float = side+world.river_angle(r)
			var pt := Vector2.from_angle(angle)*r
			var cur := Vector3(pt.x,0.94-r*0.017-smoothstep(31.0,34.5,r)*0.4,pt.y)
			if i > 0:
				var d := (cur-last).cross(Vector3.UP).normalized()*0.39
				var color := Color("54afbf").lerp(Color("163550"),smoothstep(31,34,r))
				_tri(last-d,last+d,cur-d,color)
				_tri(cur+d,last+d,cur-d,color)
			last = cur

func _pillar(base: Vector3,height: float,radius: float,top: float,c: Color,n := 5) -> void:
	for j in n:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/n)
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(j+1)/n)
		var peak := base+Vector3.UP*height
		_tri(base+a*radius,base+b*radius,peak+a*top,c)
		if top>0:
			_tri(peak+a*top,peak+b*top,base+b*radius,c)
			_tri(peak+a*top,peak+b*top,peak,c.lightened(0.13))

func _props() -> void:
	var rng := world.stream("foliage")
	for bridge in world.bridges:
		var a := Vector3(bridge[0].x,1.22,bridge[0].y)
		var b := Vector3(bridge[1].x,1.22,bridge[1].y)
		var side := (b-a).cross(Vector3.UP).normalized()*0.46
		var timber := Color("c59255")
		_tri(a-side,a+side,b-side,timber)
		_tri(b+side,b-side,a+side,timber)
		for end in [a,b]:
			for direction in [-1,1]:
				_pillar(end+side*direction-Vector3.UP,1.3,0.12,0.11,Color("794227"),4)
	for i in 2100:
		var p := Vector2(rng.randf_range(-34,34),rng.randf_range(-34,34))
		var base := _point(p)
		if base.y < 1.05 or p.length()<3.0 or world.river(p)<0.9 or world.passes.has(Vector2i((p/0.68).round())):
			continue
		var size := rng.randf_range(0.45,1.3)
		var dark := world.arrival(p) <= fraction
		base.y -= 0.22
		match world.biome(p):
			0:
				var green := Color("17483b").lerp(Color("3b8461"),rng.randf())
				var pine := Color("412950") if dark else green
				_pillar(base,1.35*size,0.48*size,0,pine)
				_pillar(base+Vector3.UP*0.59*size,1.15*size,0.36*size,0,pine.lightened(0.08))
			1:
				_pillar(base,size*1.2,0.46*size,0.1,Color("522834") if dark else Color("692e23"))
				if i%6==0:
					_pillar(base+Vector3.UP*size,0.4,0.17,0,Color("ff9243"))
			2:
				if i%2==0:
					_pillar(base,size*1.6,0.26,0.22,Color("754870") if dark else Color("a2b5ce"),4)
					_pillar(base+Vector3.UP*size*1.5,0.19,0.36,0.36,Color("555987"),4)

func _castle() -> void:
	for i in 9:
		var p := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.0)*2.25
		_pillar(p,4,0.85,0.74,Color("3d284e"))
		_pillar(p+Vector3.UP*4,1.6,0.87,0,Color("b44973"))
	_pillar(Vector3.ZERO,6.0,1.7,1.3,Color("4a3157"))
	_pillar(Vector3.UP*6,3.4,1.4,0,Color("da658d"))
