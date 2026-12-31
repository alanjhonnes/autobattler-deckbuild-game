extends "res://combat/view/arena_scenery.gd"

enum Kind { BARK, LEAVES, ROCK, GRASS, METAL, FLAME, LEAF, LITTER, PEBBLE }
const PITCH := 0.30
var rng := RandomNumberGenerator.new()
var vertex_count := 0
var mesh_builder := SurfaceTool.new()
var atmosphere: Array[ShaderMaterial] = []


func build() -> void:
	rng.seed = 9041
	for row in 2:
		mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := 83 if row == 0 else 54
		for i in count:
			var x := (i+rng.randf())*GROUND_TRAVEL/count
			var height := rng.randf_range(78.,132.) if row == 0 else rng.randf_range(72.,172.)
			_pine(x,height,-rng.randf_range(0.,85.))
		_finish("Far ridge" if row == 0 else "Pine forest",44. if row == 0 else 146.,
				1780. if row == 0 else 1550.,row)

	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_thicket()
	_tree(Vector3(348,-11,-594),1.14,1.,-24.)
	_tree(Vector3(656,-12,-624),.85,-.54,34.)
	_tree(Vector3(1162,-9,-602),1.01,-1.,-14.)
	_overhang()
	_finish("Ancient trees",424.,312.,2)

	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 7310
	_roadside()
	_undergrowth()
	var verge_seed := rng.state
	_road_debris()
	rng.state = verge_seed
	bank = _finish("Lantern and roadside",GROUND_TRAVEL,0.,3)
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 115:
		var x := rng.randf()*1280.
		var z := 587.+56.*sin(x*.018)+rng.randf_range(0.,70.)
		_tuft(Vector3(x,0,z),rng.randf_range(17.,42.),Color("113739"))
	_finish("Near ferns",1540.,0.,4).foreground = true
	_air("Moonbeams",1030.,false)
	_air("Drifting mist",735.,true)


func _air(title: String, depth: float, near_mist: bool) -> void:
	# The depth buffer lets the old trees interrupt the shafts while the
	# lower veil passes in front of them, behind the roadside foliage.
	var plane := MeshInstance3D.new()
	plane.name = title
	var quad := QuadMesh.new()
	quad.size = Vector2(4096.,200.)
	plane.mesh = quad
	plane.rotation.x = -asin(PITCH)
	plane.position = Vector3(640,98,0)+plane.basis.y*190.-plane.basis.z*depth
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air := ShaderMaterial.new()
	air.shader = preload("res://combat/view/moonveil_air.gdshader")
	air.set_shader_parameter("near_mist",near_mist)
	plane.material_override = air
	surfaces.append(air)
	atmosphere.append(air)
	add_child(plane)


func scroll(stage: float) -> void:
	super.scroll(stage)
	for air in atmosphere:
		air.set_shader_parameter("stage",stage)


func _point(x: float, y: float, z: float, shade := 1.) -> void:
	vertex_count += 1
	mesh_builder.set_uv(Vector2(x,y)/Vector2(1280,560))
	mesh_builder.set_color(Color(shade,shade,shade))
	mesh_builder.add_vertex(Vector3(x-640,280-y,z))


func _pine(x: float, height: float, depth: float) -> void:
	# Stagger the drooping boughs around the trunk in three dimensions.
	var top := 216.-height+25.*exp(-pow((x-940.)/120.,2.))
	for tier in 12:
		var f := tier/11.
		var y := top+height*f*.85
		var radius := height*(.052+f*.21)
		for i in 12:
			var a := i*TAU/12.+tier*1.7
			var b := a+.73
			var r := radius*rng.randf_range(.72,1.17)
			var drop := height*rng.randf_range(.10,.21)
			_point(x,y,depth,1.)
			_point(x+cos(a)*r,y+drop,depth+sin(a)*r,.56)
			_point(x+cos(b)*r,y+drop*.86,depth+sin(b)*r,.75)



func _vertex(p: Vector3, n: Vector3, color: Color, kind: Kind, uv := Vector2.ZERO, sway := 0.) -> void:
	mesh_builder.set_normal(n)
	mesh_builder.set_color(color)
	mesh_builder.set_uv(uv)
	mesh_builder.set_uv2(Vector2(kind,sway))
	mesh_builder.add_vertex(p)
	vertex_count += 1


func _join(start: int, count: int) -> void:
	for i in count:
		var a := start+i
		var b := a+count+1
		for k in [a,b,a+1,b,b+1,a+1]:
			mesh_builder.add_index(k)


# Tapered rings follow each fork, keeping the grain aligned with the limb.
func _limb(path: Array[Vector3], radii: Array, tint: Color, kind := Kind.BARK, sides := 9, twist := 0.) -> void:
	var length := 0.
	var axis := Vector3.BACK
	for j in path.size():
		var prev := path[maxi(0,j-1)]
		var direction := (path[mini(j+1,path.size()-1)]-prev).normalized()
		if absf(direction.dot(axis)) > .95:
			axis = Vector3.RIGHT
		var across := direction.cross(axis).normalized()
		axis = across.cross(direction).normalized()
		length += prev.distance_to(path[j])
		for i in sides+1:
			var a := TAU*i/sides+length*twist
			var n := across*cos(a)+axis*sin(a)
			var r := float(radii[j])
			if twist != 0.:
				r *= 1.+.11*sin(a*5.-length*twist*3.)+.065*cos(a*3.+j*.8)
			_vertex(path[j]+n*r,n,tint,kind,Vector2(a*radii[0],length))
		if j:
			_join(vertex_count-2*(sides+1),sides)


func _stone(center: Vector3, size: Vector3, tint: Color, kind := Kind.ROCK) -> void:
	var sides := 7
	var offset := rng.randf()*TAU
	for j in 5:
		var v := j*PI/4.
		for i in sides+1:
			var a := offset+TAU*i/sides
			var n := Vector3(cos(a)*sin(v),cos(v),sin(a)*sin(v))
			var variation := 1.+.13*sin(3.*a+j)
			_vertex(center+n*size*variation,n,tint,kind)
		if j:
			_join(vertex_count-2*(sides+1),sides)


# Stagger scrawny, mist-shrouded trees behind the main trunks. Keep an
# opening over the moon and a second one where it appears after the walk.
func _thicket() -> void:
	for i in 26:
		var x := (i+rng.randf())*GROUND_TRAVEL/26.
		if absf(x-940.) < 94. or absf(x-75.) < 57.:
			continue
		var foot := Vector3(x,-46,rng.randf_range(-924.,-750.))
		var bend := rng.randf_range(-46.,46.)
		var h := rng.randf_range(103.,230.)
		var r := rng.randf_range(4.,16.)
		var joint := foot+Vector3(bend*.25,h*.53,5.)
		var tip := foot+Vector3(bend,h,0)
		_limb([foot-Vector3.UP*110.,foot,foot+Vector3(-bend*.18,44,2),joint,tip],
				[r*1.9,r*1.3,r,r*.69,2.],Color("132339"))
		_limb([joint,tip+Vector3(-bend*1.6,h*-.12,5)],[r*.53,1.],Color("142234"))
		for j in 8:
			var at := tip+Vector3(rng.randf_range(-55.,55.),rng.randf_range(-30.,25.),rng.randf_range(-14.,14.))
			_spray(at,rng.randf_range(21.,48.),Color("0b2b39"),false)


# Cut the corners of thick limbs while keeping the fork and tip attached.
func _bough(path: Array[Vector3], radii: Array, bark: Color, twist: float, sides: int) -> void:
	var points: Array[Vector3] = [path[0]]
	var widths := [radii[0]]
	for i in range(1,path.size()-1):
		for neighbor in [i-1,i+1]:
			points.append(path[i].lerp(path[neighbor],.24))
			widths.append(lerpf(radii[i],radii[neighbor],.24))
	points.append(path.back())
	widths.append(radii.back())
	_limb(points,widths,bark,Kind.BARK,sides,twist)


func _tree(foot: Vector3, size: float, lean: float, crook: float) -> void:
	var bark := Color("302939").lerp(Color("4b3e39"),rng.randf())
	var path: Array[Vector3] = [foot]
	var radii := [72.,51.,39.,34.,30.,32.,25.,19.,14.,6.]
	for i in range(1,radii.size()):
		var y := i*25.
		var x := y*.23*lean+crook*sin(y*.035)*(.46+y*.003)
		path.append(foot+Vector3(x,y,12.*sin(y*.041+lean))*size)
		radii[i] *= size
	radii[0] *= size
	_bough(path,radii,bark,lean*.009,21)
	for i in 10:
		var a := TAU*i/10.+rng.randf_range(-.21,.21)
		var d := Vector3(cos(a),0,sin(a))*size
		var root := foot+d*rng.randf_range(92.,158.)
		var elbow := foot+d*57.+Vector3.UP*26.*size
		_limb([path[3],path[1]+d*31.,elbow,root.lerp(elbow,.4)+Vector3(5,4,12),root],
				[10.*size,19.*size,13.*size,7.*size,1.],bark,Kind.BARK,9,.015)
	for i in 7:
		var side := -1. if i%2 else 1.
		var reach := rng.randf_range(85.,179.)*size
		if foot.x > 1100. and side < 0.:
			reach *= .64
		var base := path[3+i%6]
		var tip := base+Vector3(side*reach,rng.randf_range(57.,111.)*size,rng.randf_range(-53.,51.))
		var limb: Array[Vector3] = [base]
		for j in range(1,6):
			var t := j/6.
			var p := base.lerp(tip,t)
			p.y += sin(t*TAU)*rng.randf_range(10.,24.)+rng.randf_range(-6.,6.)
			p.z += 16.*sin(t*PI+i)
			limb.append(p)
		limb.append(tip)
		_bough(limb,[18.*size,15.*size,11.*size,9.*size,6.,3.,.8],bark,.013*side,10)
		if i == 0 or i == 3:
			_trailing_vine(limb[3]+Vector3.BACK*6.,34.+17.*sin(foot.x+i))
		for j in [2,4]:
			var twig: Vector3 = limb[j]
			var end := twig+Vector3(side*rng.randf_range(24.,59.),rng.randf_range(31.,62.),29.)
			_limb([twig,twig.lerp(end,.46)+Vector3(-side*14.,6,3),end,end+Vector3(side*22,4,2)],
					[6.*size,4.,2.,.4],bark)
			_spray(end,21.,Color("174037"))
		for j in 8:
			var at := tip+Vector3(rng.randf_range(-51.,51.),rng.randf_range(-14.,38.),rng.randf_range(-36.,36.))*size
			_spray(at,rng.randf_range(18.,41.)*size,Color("082334").lerp(Color("275939"),rng.randf()))


func _trailing_vine(start: Vector3, length: float) -> void:
	var prev := start
	for i in range(1,10):
		var point := start+Vector3(3.*sin(i*.81),-length*i/9.,1.)
		_limb([prev,point],[.78,.67],Color("365333"),Kind.GRASS,4)
		var tip := point+Vector3(6. if i%2 else -6.,-6.,1.)
		_leaf(point,tip,2.1,Color("416a36"))
		prev = point


# A ragged inner mass with individual leaf blades extending past the silhouette.
func _spray(at: Vector3, r: float, tint: Color, detailed := true) -> void:
	var tilt := rng.randf_range(-.55,.55)
	var along := Vector3(cos(tilt),sin(tilt),0.)
	var up := Vector3(-sin(tilt),cos(tilt),0.)
	var h := rng.randf_range(.48,.89)
	for y in [-1.,1.]:
		for x in [-1.,1.]:
			var offset: Vector3 = along*x+up*y*h
			_vertex(at+offset*r,Vector3.BACK,tint,Kind.LEAVES,Vector2(x,y),.7)
	_join(vertex_count-4,1)
	if not detailed:
		return
	for i in 13:
		var a := rng.randf()*TAU
		var d := along*cos(a)+up*sin(a)*h
		var p := at+d*r*rng.randf_range(.45,.87)+Vector3.BACK*rng.randf_range(2.,13.)
		var tip := p+(d+Vector3.DOWN*.31)*rng.randf_range(5.,11.)
		_leaf(p,tip,rng.randf_range(1.3,3.4),tint.lerp(Color("69954c"),rng.randf()*.44))


func _leaf(base: Vector3, tip: Vector3, width: float, tint: Color) -> void:
	var side := (tip-base).cross(Vector3.BACK).normalized()*width
	var mid := base.lerp(tip,.46)+Vector3.UP*width*.6
	var n := Vector3(0,.65,.76)
	_vertex(base,n,tint.darkened(.4),Kind.LEAF,Vector2.ZERO,.7)
	_vertex(mid-side,n,tint,Kind.LEAF,Vector2.ZERO,.98)
	_vertex(mid+side,n,tint.lightened(.14),Kind.LEAF,Vector2.ZERO,.98)
	_vertex(tip,n,tint.lightened(.22),Kind.LEAF,Vector2.ZERO,1.25)
	_join(vertex_count-4,1)


func _overhang() -> void:
	# Clusters on the low branches frame the sky, leaving a break over the road.
	for center: Vector3 in [Vector3(273,201,-556),Vector3(436,215,-555),Vector3(1112,209,-566)]:
		for i in 54:
			var x := rng.randf_range(-125.,125.)
			var at := center+Vector3(x,rng.randf_range(-19.,30.)+.14*absf(x),rng.randf_range(-17.,47.))
			var radius := rng.randf_range(12.,38.)
			_spray(at,radius,Color("082132").lerp(Color("195343"),rng.randf()))


func _tuft(base: Vector3, height: float, tint: Color) -> void:
	for i in 13:
		var a := i*2.4
		var reach := Vector3(cos(a),0,sin(a))*rng.randf_range(.12,1.)*height
		var side := Vector3(-sin(a),0,cos(a))*height*.09
		var up := Vector3.UP*height*rng.randf_range(.5,1.2)
		var mid := base+reach*.53+up*.71
		var n := (Vector3.UP+reach/height).normalized()
		_vertex(base-side*.3,n,tint.darkened(.65),Kind.GRASS)
		_vertex(base+side*.3,n,tint.darkened(.65),Kind.GRASS)
		_vertex(mid-side,n,tint,Kind.GRASS,Vector2.ZERO,.65)
		_vertex(mid+side,n,tint.lightened(.08),Kind.GRASS,Vector2.ZERO,.65)
		_join(vertex_count-4,1)
		_vertex(base+reach+up,n,tint.lightened(.19),Kind.GRASS,Vector2.ZERO,1.6)
		for k in [3,2,1]:
			mesh_builder.add_index(vertex_count-k)


func _undergrowth() -> void:
	# Low brush softens the far edge of the ground between the taller shrubs.
	for i in 92:
		var at := Vector3(i*GROUND_TRAVEL/92.,8.,-648.+rng.randf_range(-7.,7.))
		_spray(at,rng.randf_range(18.,33.),Color("0c2932"),false)
	# Arching fern fronds grow in small groups along the road.
	for x in [28.,178.,272.,402.,565.,726.,829.,998.,1033.,1209.]:
		var foot := Vector3(x,2.,rng.randf_range(-469.,-435.))
		for i in 6:
			var reach := rng.randf_range(-35.,35.)
			var h := rng.randf_range(23.,46.)
			var tint := Color("21614a").lerp(Color("73974a"),rng.randf()*.68)
			var prev := foot
			for j in range(1,9):
				var t := j/8.
				var p := foot+Vector3(reach*t,h*t*(1.9-1.12*t),8.*t)
				_leaf(prev,p,1.,tint)
				var across := (p-prev).cross(Vector3.BACK).normalized()*(8.-6.*t)
				var tip := p+(p-prev).normalized()*4.
				_leaf(p,tip+across,1.45,tint)
				_leaf(p,tip-across,1.45,tint)
				prev = p


func _road_debris() -> void:
	rng.seed = 8423
	# A few loose drifts collect along the verges. Give each leaf a raised
	# midrib and a curled tip so the two sides catch different amounts of light.
	var colors := [Color("bf6232"),Color("994220"),Color("bb813b"),Color("8b562b")]
	for i in 45:
		var pile := i < 9
		var center := Vector3(rng.randf()*GROUND_TRAVEL,0.,rng.randf_range(-395.,456.))
		if pile:
			center.z = [-313.,343.,-92.,414.,287.,-356.,-204.,402.,-372.][i]
			center.x = (i+.45)*GROUND_TRAVEL/9.
		for j in (rng.randi_range(6,11) if pile else 1):
			var p := center+Vector3(rng.randfn(0.,11.),.5+j*.09,rng.randfn(0.,15.))
			var a := rng.randf()*TAU
			var axis := Vector3(cos(a),0.,sin(a))*rng.randf_range(5.,9.)
			var side := axis.cross(Vector3.UP)*rng.randf_range(.43,.68)
			var tint: Color = colors[rng.randi_range(0,colors.size()-1)]
			var first := vertex_count
			_vertex(p-axis,Vector3.UP,tint,Kind.LITTER)
			_vertex(p+side,Vector3.UP,tint.darkened(.27),Kind.LITTER)
			_vertex(p+axis+Vector3.UP*1.3,Vector3.UP,tint,Kind.LITTER)
			_vertex(p-side,Vector3.UP,tint.lightened(.13),Kind.LITTER)
			_vertex(p+Vector3.UP*2.,Vector3.UP,tint,Kind.LITTER)
			for k in [0,1,4,1,2,4,2,3,4,3,0,4]:
				mesh_builder.add_index(first+k)
	for i in 42:
		var center := Vector3(rng.randf()*GROUND_TRAVEL,0.,rng.randf_range(-415.,475.))
		for j in rng.randi_range(2,6):
			var at := center+Vector3(rng.randfn(0.,14.),0.,rng.randfn(0.,11.))
			var r := rng.randf_range(1.3,5.8)
			var tint := Color("44383a").lerp(Color("888077"),rng.randf())
			_stone(at,Vector3(r*1.3,r*.54,r),tint,Kind.PEBBLE)


func _roadside() -> void:
	for i in 205:
		var x := rng.randf()*1280.
		var r := rng.randf_range(14.,43.)
		var y := 8.+12.*sin(x*.028)+5.*cos(x*.047)+rng.randf_range(-5.,14.)
		_spray(Vector3(x,y,-562+rng.randf_range(-40.,34.)),r,Color("07182d").lerp(Color("174735"),rng.randf()))
	for i in 260:
		var x := rng.randf()*1280.
		var z := -498.+sin(x*.024)*32.+rng.randf_range(-42.,30.)
		_tuft(Vector3(x,0,z),rng.randf_range(8.,32.),Color("113934").lerp(Color("43633c"),rng.randf()))
	for i in 145:
		var p := Vector3(rng.randf()*1280.,0,rng.randf_range(-457.,516.))
		var r := rng.randf_range(1.5,5.)
		if i < 26:
			p.z = -500.+rng.randf_range(-28.,43.)
			r = rng.randf_range(9.,37.)
		_stone(p,Vector3(r,r*.66,r*.83),Color("555668"))
	_lantern()
	var hub := Vector3(1104,28,-464)
	for i in 11:
		var a := TAU*i/12.-.23
		var b := a+TAU/12.
		var end := hub+Vector3(cos(a),sin(a),.27*sin(a))*42.
		_limb([end,hub+Vector3(cos(b),sin(b),.27*sin(b))*42.],[4.,4.],Color("79503b"))
		if i%2 == 0:
			_limb([hub,end],[3.,2.],Color("956742"))
	_stone(hub,Vector3(8,8,11),Color("49322e"))


func _lantern() -> void:
	var base := Vector3(104,0,-489)
	var wood := Color("71442b")
	var iron := Color("3a2932")
	_limb([base,base+Vector3(7,163,0),base+Vector3(7,164,0)],[8.,6.,0.],wood)
	_limb([base+Vector3(-15,131,0),base+Vector3(68,150,0)],[6.,5.],wood)
	_limb([base+Vector3(6,99,0),base+Vector3(38,143,0)],[4.,4.],wood)
	var lamp := base+Vector3(54,104,0)
	_limb([lamp+Vector3.UP*15,lamp+Vector3.UP*43],[1.3,1.3],iron,Kind.METAL)
	_limb([lamp+Vector3.UP*22,lamp+Vector3.UP*11,lamp+Vector3.UP*10],[2.,16.,0.],iron,Kind.METAL)
	_limb([lamp-Vector3.UP*11,lamp+Vector3.UP*11],[10.,12.],Color.WHITE,Kind.FLAME)
	_limb([lamp-Vector3.UP*11,lamp-Vector3.UP*14,lamp-Vector3.UP*18],[14.,13.,1.],iron,Kind.METAL)
	for i in 6:
		var d := Vector3(cos(i*PI/3),0,sin(i*PI/3))
		_limb([lamp+d*10-Vector3.UP*12,lamp+d*12+Vector3.UP*12],[1.5,1.5],iron,Kind.METAL,5)


func _finish(title: String, speed: float, depth: float, row: int) -> Layer:
	var span := Layer.new()
	span.name = title
	span.travel_per_fight = speed
	add_child(span)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://combat/view/moonveil_trees.gdshader")
	surface.set_shader_parameter("row",row)
	surfaces.append(surface)
	var trees := MeshInstance3D.new()
	trees.mesh = mesh_builder.commit()
	trees.material_override = surface
	if row < 2:
		trees.rotation.x = -asin(PITCH)
		trees.position = Vector3(640,98,0)-trees.basis.z*depth
	elif row == 2:
		# Recess the entire tree mesh along the camera axis. Even the longest
		# roots must sit behind the back edge of the road throughout travel.
		trees.position = -Vector3(0.,PITCH,sqrt(1.-PITCH*PITCH))*depth
	span.add_child(trees)
	vertex_count = 0
	mesh_builder.clear()
	return span


func draw_ambient(canvas: Node2D, clock: float) -> void:
	# Loose leaves spiral down through the gap between trunks and bushes.
	var width := GROUND_TRAVEL+2.*canvas.position.x
	for i in roundi(22*particle_density):
		var phase := i*3.81+clock*(1.5+.12*(i%5))
		var age := fposmod(i*.618+clock*(.087+.006*(i%7)),1.)
		var x := i*147.5+age*104.+26.*sin(phase)+layers[2].position.x
		var at := Vector2(fposmod(x,GROUND_TRAVEL),79.+age*227.+6.*sin(phase*2.))
		var tip := Vector2.from_angle(.72*sin(phase+1.))*4.5
		var side := tip.orthogonal()*(.12+.38*absf(cos(phase*1.74)))
		var leaf := Color("cf8c45") if i%3 == 0 else Color("97bc6d")
		leaf.a = .85*sin(age*PI)
		for offset: float in [0.,-GROUND_TRAVEL,GROUND_TRAVEL]:
			var p := at+Vector2.RIGHT*offset
			if absf(p.x-640.) < width*.5+6.:
				canvas.draw_colored_polygon([p-tip,p+side,p+tip,p-side],leaf)
				canvas.draw_line(p-tip,p+tip,leaf.lightened(.34),.7)
	# Water falls from the branches, then scatters on the verge.
	for i in roundi(29*particle_density):
		var age := fposmod(clock*(.27+.011*(i%7))+i*.713,1.)
		var x := fposmod(i*293.71-bank_offset,GROUND_TRAVEL)
		var at := Vector2(x,279.+21.*sin(i*5.6))
		if age < .66:
			at.y -= 166.*(1.-pow(age/.66,2.))
			canvas.draw_line(at,at+Vector2(0.,-11.*age),Color(.66,.88,1.,.48*age),1.)
		else:
			var t := (age-.66)/.34
			for side in [-1.,1.]:
				var drop := at+Vector2(side*8.*t,-18.*t*(1.-t))
				canvas.glow(drop,1.9,Color("b3e5ff"),.61*(1.-t))
