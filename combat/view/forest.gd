extends "res://combat/view/arena_scenery.gd"

@export var detail_seed := 438
@export_range(0,2,.1) var density := 1.0

# UV.x selects the surface in forest_props. UV.y is wind strength, and UV2
# follows the grain along each limb or the radial profile of a mushroom.
enum Surface { TRUNK = -4, MOSS, LEAF, ROCK, WOOD, CAP, GILLS, STEM }
const BARK := Color("624439")
const Mushroom = preload("res://combat/view/mushroom_marker.gd")
const SPAN := 1280.0

var rng := RandomNumberGenerator.new()
var detail := RandomNumberGenerator.new()
var clusters: Array[Mushroom] = []

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var tags := PackedVector2Array()
var coords := PackedVector2Array()
var indices := PackedInt32Array()


func present(clock: float) -> void:
	super.present(clock)
	var pixels := get_viewport().get_visible_rect().size
	var margin := (pixels.x*get_viewport().get_camera_3d().size/pixels.y-SPAN)*.5
	for cluster in clusters:
		cluster.present(clock,margin)


func draw_ambient(canvas: Node2D, clock: float) -> void:
	_scatter(canvas,clock,false)


func draw_foreground(canvas: Node2D, clock: float) -> void:
	_scatter(canvas,clock,true)


func _scatter(canvas: Node2D, clock: float, near: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	for cluster in clusters:
		if (cluster.position.z > 0) == near:
			cluster.scatter(canvas,camera,clock)


func build() -> void:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://combat/view/forest_props.gdshader")
	surfaces.append(surface)
	_begin(detail_seed)
	for marker in $Grove.get_children():
		_tree(marker.position,marker.radius,false)
	# Sink the root flares into the dirt, including at the back of the grove.
	_span(32).position = Vector3(0,-32,-180)
	_begin(detail_seed+1)
	for marker in $Canopy.get_children():
		_tree(marker.position,marker.radius,true)
	_span(128).position = Vector3(0,-24,-180)
	_begin(detail_seed+2)
	for i in roundi(52*density):
		var at := Vector3(rng.randf_range(0,1280),0,rng.randf_range(-536,-393))
		_rock(at,rng.randf_range(9,24))
		_tuft(at,detail.randf_range(15,41))
	for i in roundi(111*density):
		var p := Vector3(rng.randf_range(0,1280),0,rng.randf_range(-386,-272))
		var r := rng.randf_range(6,29)
		_rock(p,r*.73)
		_tuft(p+Vector3(4,2,18),r*1.24)
	_understory(-285,47)
	_bank(GROUND_TRAVEL,false)
	_begin(detail_seed+3)
	for marker in $Roots.get_children():
		var p: Vector3 = marker.position
		var side := 1 if p.x < 640 else -1
		for i in 4:
			var end := p+Vector3(side*(156+i*51),-16,27-i*12)
			_root(p+Vector3(0,33-i*9,0),end,marker.radius*(1-.16*i),27)
		for j in roundi(36*density):
			var at := p+Vector3(side*rng.randf_range(0,283),0,rng.randf_range(-19,23))
			_rock(at,rng.randf_range(10,39))
			_tuft(at+Vector3(0,7,13),rng.randf_range(14,33))
	_understory(317,38)
	_bank(1664,true)


func _begin(seed_value: int) -> void:
	rng.seed = seed_value
	detail.seed = seed_value*173
	vertices.clear()
	normals.clear()
	colors.clear()
	tags.clear()
	coords.clear()
	indices.clear()


func _span(speed: float) -> Node3D:
	var span := Node3D.new()
	var geometry := ArrayMesh.new()
	if vertices.size():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = tags
		arrays[Mesh.ARRAY_TEX_UV2] = coords
		arrays[Mesh.ARRAY_INDEX] = indices
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		# Include the overhang of broad branches on both sides of a seam.
		for i in range(-1,3):
			var part := MeshInstance3D.new()
			part.mesh = geometry
			part.material_override = surfaces[0]
			part.position.x = i*SPAN
			span.add_child(part)
	layer(span,speed)
	return span


func _vertex(p: Vector3, n: Vector3, tint: Color, kind: Surface, uv := Vector2.ZERO, wind := 0.) -> void:
	vertices.append(p)
	normals.append(n)
	colors.append(tint)
	tags.append(Vector2(kind,wind))
	coords.append(uv)


func _quad(a: int, b: int, c: int, d: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)
	indices.append(a)
	indices.append(c)
	indices.append(d)


# Adjacent rings share their edge vertices so light wraps around the wood.
func _limb(path: PackedVector3Array, radii: Array, color: Color, kind := Surface.WOOD) -> void:
	var sides := 16 if radii[0] > 17 else 7
	if kind == Surface.MOSS or kind == Surface.ROCK:
		sides = 8
	var phase := rng.randf()-.5-PI*.5
	var along := 0.
	var tint := color.srgb_to_linear()
	for i in path.size():
		var axis := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var across := axis.cross(Vector3.BACK).normalized()
		var front := across.cross(axis)
		if i:
			along += path[i].distance_to(path[i-1])
		for j in sides+1:
			var turn := float(j)/sides
			var a := turn*TAU+phase+i*.079
			var n := across*cos(a)+front*sin(a)
			var radius: float = radii[i]*(1+.095*sin((j%sides)*17+i*.58))
			var uv := Vector2(turn*TAU*maxf(4,radii[0]),along)
			if kind == Surface.STEM:
				uv.y = float(i)/(path.size()-1)
			var v := vertices.size()
			_vertex(path[i]+n*radius,n,tint,kind,uv)
			if i and j:
				_quad(v-sides-2,v-sides-1,v,v-1)


func _root(p: Vector3, end: Vector3, r: float, arch: float, moss := true) -> void:
	var path := PackedVector3Array()
	var radii := []
	var phase := rng.randf_range(0,TAU)
	for i in 10:
		var t := i/9.0
		var q := p.lerp(end,t)
		q.y += sin(PI*t)*(arch+sin(phase+t*8)*r*.55)
		q.z += sin(t*5)*r*.4
		path.append(q)
		radii.append(r*(1-.96*t))
	_limb(path,radii,BARK)
	# Moving a canopy marker must not change the detail seed for later trees.
	if moss and r > 13:
		_carpet(path,radii)
	for j in range(2,8):
		if rng.randf() < .57*density:
			var at: Vector3 = path[j]+Vector3.UP*radii[j]*.68
			_tuft(at,radii[j]*.71)


func _tree(p: Vector3, r: float, close: bool) -> void:
	var lean := rng.randf_range(-1.4,1.4)
	var path := PackedVector3Array()
	var radii := []
	for i in 9:
		var t := i/8.0
		var q := p+Vector3(r*(sin(t*7)*.24+lean*t),t*353-16,0)
		path.append(q)
		radii.append(r*(.74+.77*exp(-t*11)-t*.23))
	_limb(path,radii,BARK if close else Color("32443f"),Surface.TRUNK)
	for j in 7:
		var dx := rng.randf_range(1.45,3.8)*r*(-1 if j%2 else 1)
		var foot := p+Vector3(dx,-8,rng.randf_range(12,79))
		_root(path[1]+Vector3(0,0,r*.53),foot,r*.57,rng.randf_range(-21,32),close)
	for side: int in [-1,1]:
		var start := path[3]+Vector3.UP*rng.randf_range(-31,52)
		var end := start+Vector3(side*rng.randf_range(123,302),rng.randf_range(108,183),14)
		_root(start,end,r*.52,-25,close)
		if close:
			for j in 5:
				var vine := start.lerp(end,.14+.13*j)
				vine.y -= 15
				_vine(vine,detail.randf_range(31,99))
			for j in 12:
				var at := start.lerp(end,rng.randf_range(.32,1.0))
				at.y += rng.randf_range(-21,23)
				_crown(at)


func _rock(p: Vector3, r: float) -> void:
	var c := Color("474455").lerp(Color("767379"),rng.randf())
	_limb([p-Vector3.UP*6,p+Vector3.UP*r*.41,p+Vector3(r*.25,r*.72,0)],[r,r*.8,.2],c,Surface.ROCK)


func _leaf(p: Vector3, tip: Vector3, width: float, c: Color, wind := 1.3) -> void:
	var side := (tip-p).cross(Vector3.BACK).normalized()*width
	var mid := p.lerp(tip,.46)
	var ridge := mid+Vector3(0,1,width*.52)
	var tint := c.srgb_to_linear()
	for sign_x: int in [-1,1]:
		var v := vertices.size()
		var base := p+side*sign_x
		var n := (base-p).cross(ridge-p).normalized()*sign_x
		if n.z < 0:
			n = -n
		_vertex(p,n,tint*.43,Surface.LEAF)
		_vertex(mid+side*sign_x,n,tint,Surface.LEAF,Vector2.ZERO,wind*.41)
		_vertex(tip,n,tint*1.27,Surface.LEAF,Vector2.ZERO,wind)
		_vertex(ridge,n,tint*1.18,Surface.LEAF,Vector2.ZERO,wind*.44)
		_quad(v,v+1,v+2,v+3)
		tint *= .51


func _crown(p: Vector3) -> void:
	for i in 16:
		var at := p+Vector3(rng.randf_range(-26,26),rng.randf_range(-13,16),rng.randf_range(-18,18))
		var tip := at+Vector3(rng.randf_range(-24,24),rng.randf_range(-24,9),7)
		_leaf(at,tip,rng.randf_range(4,10),Color("183c33").lerp(Color("89ac45"),rng.randf()))


func _tuft(p: Vector3,h: float) -> void:
	for i in 7:
		var end := p+Vector3(rng.randf_range(-1,1),rng.randf_range(.28,1.1),rng.randf_range(-.6,.6))*h
		_leaf(p,end,h*.13,Color("315746").lerp(Color("a9c849"),rng.randf()))


func _vine(p: Vector3, h: float) -> void:
	var from := p
	var tint := Color("448954")
	for i in 12:
		var tip := p+Vector3(sin(i*.49+p.x)*4.,-h*(i+1)/12.,2)
		_leaf(from,tip,1.6,tint,.32)
		if detail.randf()<.66*density:
			var bud := tip+Vector3((1-i%2*2)*detail.randf_range(4,12),-8,1)
			_leaf(tip,bud,3.2,tint.lightened(detail.randf()*.21))
		from = tip


func _carpet(path: PackedVector3Array, radii: Array) -> void:
	for i in range(1,path.size()-1):
		if detail.randf() > .76*density:
			continue
		var radius: float = radii[i]
		var p := path[i]+Vector3(0,.8,.42)*radius
		for j in 3:
			var at := p+Vector3(detail.randf_range(-.4,.4),detail.randf()*.12,detail.randf_range(-.1,.39))*radius
			var r := detail.randf_range(.25,.60)*radius
			_limb([at-Vector3.UP*r*.34,at,at+Vector3.UP*r*.38,at+Vector3.UP*r*.54],[r*.62,r,r*.71,.15],Color("709849"),Surface.MOSS)
			for k in 3:
				var base := at+Vector3(detail.randf_range(-.65,.65),.32,.4)*r
				var tip := base+Vector3(detail.randf_range(-4,4),detail.randf_range(3,9),2)
				_leaf(base,tip,1.3,Color("9fc950"),.52)


func _understory(z: float, count: int) -> void:
	for i in roundi(count*density):
		var at := Vector3(detail.randf()*SPAN,0,z+detail.randf_range(-35,32))
		var h := detail.randf_range(13,43)
		_fern(at,h)
		if i%3 == 0:
			for j in 4:
				var stem := at+Vector3(detail.randf_range(-17,17),0,11)
				var center := stem+Vector3(detail.randf_range(-5,5),h*detail.randf_range(.48,.95),2)
				_leaf(stem,center,.83,Color("6f996b"),.6)
				for k in 4:
					var ray := Vector2.from_angle(k*PI*.5+j*.7)*detail.randf_range(2.2,4.5)
					_leaf(center,center+Vector3(ray.x,ray.y,1.),1.27,Color("ffeeb0"),.6)


func _fern(p: Vector3,h: float) -> void:
	var tint := Color("3d935d").lerp(Color("bed150"),detail.randf())
	for j in 3:
		var dir := (j-1)*.82+detail.randf_range(-.32,.32)
		var last := p
		for k in 6:
			var t := (k+1)/6.
			var at := p+Vector3(t*dir,t*(1.-.45*t*absf(dir)),.18*t)*h
			_leaf(last,at,1.1,tint,.6)
			for s: int in [-1,1]:
				var axis := Vector3(s+dir*.59,.74-dir*s,.2)
				var tip := at+axis*h*(.12+.12*sin(PI*t))
				_leaf(at,tip,h*.055,tint,.81)
			last = at


func _bank(speed: float, near: bool) -> void:
	var first := clusters.size()
	for marker: Mushroom in $Mushrooms.get_children():
		if (marker.position.z > 0) == near:
			_cluster(marker)
			clusters.append(marker)
	var strip := _span(speed)
	# Leave three clear lanes between the mushroom banks.
	strip.position.z = 327 if near else -280
	if near:
		mark_foreground(strip)
	else:
		bank = strip
	for i in range(first,clusters.size()):
		var cluster := clusters[i]
		cluster.illuminate(strip)


func _cluster(marker: Mushroom) -> void:
	var p := marker.position
	var r := marker.radius
	var tint := marker.tint()
	var side := 1 if detail.randf()>.5 else -1
	var spacing := [0.,-1.38,1.12,-.71,1.87,-2.31]
	var count := detail.randi_range(3,6)
	for i in count:
		var size := r if i==0 else r*detail.randf_range(.83,1.2)*.73**i
		var offset := float(spacing[i])*side*r*detail.randf_range(.88,1.1)
		var base := p+Vector3(offset,-minf(i*1.2,p.y),3*i)
		var tilt := detail.randf_range(-.32,.32)
		var height := detail.randf_range(1.58,2.31) if i==0 else detail.randf_range(1.23,2.)
		var cap := base+Vector3(clampf(-tilt*r*1.25,-5,5),size*height,1)
		if i == 0:
			marker.cap = cap
		var bend := base.lerp(cap,.48)+Vector3(tilt*size*.92,0,0)
		_limb([base,bend,cap],[size*.23,size*.12,size*.26],tint,Surface.STEM)
		_cap(cap,size,tilt,tint)


func _cap(center: Vector3, r: float, tilt: float, tint: Color) -> void:
	var sides := 24 if r>=10 else 12
	var up := Vector3(-tilt,1,0).normalized()
	var side := up.cross(Vector3.BACK)
	var dye := tint.srgb_to_linear()
	var height := detail.randf_range(.55,1.08)
	# The underside has its own rim vertices for distinct gill normals.
	for kind in [Surface.GILLS,Surface.CAP]:
		var profile := [Vector2(.05,-.23),Vector2(.64,-.13),Vector2(1,0)]
		if kind == Surface.CAP:
			profile = [Vector2(1,0),Vector2(.98,.16),Vector2(.74,.59),Vector2(.42,.89),Vector2(.01,1)]
		for i in profile.size():
			var ring: Vector2 = profile[i]
			for j in sides+1:
				var angle := j*TAU/sides
				var uv := Vector2.from_angle(angle)*ring.x
				var radial := side*uv.x+Vector3.BACK*uv.y
				var wave := sin(angle*5.+center.x)*.046+cos(angle*3.)*.042
				var pos := center+r*(radial*(1.+wave)+up*(ring.y*height+wave*ring.x))
				var n := (radial+up*ring.y).normalized() if kind==Surface.CAP else -up
				var v := vertices.size()
				_vertex(pos,n,dye,kind,uv)
				if i and j:
					_quad(v-sides-2,v-sides-1,v,v-1)
