extends "res://combat/view/arena_scenery.gd"

const IRON := Color("2b1926")
const GOLD := Color("d59445")
const RED := Color("802333")
const TARNISH := Color("965337")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var origin := Vector3.ZERO
var weathered := false
var lamps: Array[OmniLight3D] = []


func mount() -> void:
	super.mount()
	# Include the copies straddling the edge of the scrolling panorama.
	for child in bank.get_children():
		if child is OmniLight3D:
			lamps.append(child)


func present(clock: float) -> void:
	super.present(clock)
	for lamp in lamps:
		var t := clock+fposmod(lamp.position.x,GROUND_TRAVEL)
		lamp.light_energy = 2.3+.65*sin(t*8.)+.36*sin(t*13.)+.22*sin(t*23.)


func build() -> void:
	rng.seed = 730
	var material := ShaderMaterial.new()
	material.shader = preload("res://combat/view/crimson_props.gdshader")
	surfaces.append(material)
	for depth in 4:
		var span := Layer.new()
		span.travel_per_fight = [72.,330.,GROUND_TRAVEL,1490.][depth]
		span.foreground = depth == 3
		add_child(span)
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match depth:
			0:
				_keep()
			1:
				bank = span
				weathered = true
				_colossus()
				_trebuchet()
				weathered = false
				for i in 24:
					origin = Vector3(i*53,-24,-645)
					_beam(Vector2.ZERO,Vector2(rng.randf_range(-21,21),rng.randf_range(45,89)),3,Color("55202b"))
				_ridge(span)
			2:
				for x in [66,330,856,1165]:
					_standard(x,rng.randf_range(95,167))
				_debris(false)
				_ground_cover()
			3:
				_debris(true)
		var props := MeshInstance3D.new()
		props.mesh = mesh.commit()
		props.material_override = material
		span.add_child(props)


func _ridge(span: Node3D) -> void:
	# Bury the wheels and stake ends behind a continuous lip on their own travel layer.
	origin = Vector3(0,0,-600)
	var left := Vector2.ZERO
	for i in 80:
		var right := Vector2((i+1)*16,0 if i==79 else rng.randf_range(-4,7))
		_face([Vector2(left.x,-84),left,right,Vector2(right.x,-84)],Color("391c29"))
		_beam(left,right,2,Color("7a3430"),1)
		left = right
	for site: Vector2 in [Vector2(29,.75),Vector2(285,1.08),Vector2(598,.66),Vector2(675,1.16),Vector2(1094,.89)]:
		origin = Vector3(site.x,0,-588)
		for i in 7:
			var x := rng.randf_range(-22,22)*site.y
			_beam(Vector2(x-10,0),Vector2(x+11,rng.randf_range(5,17)),6,IRON,2)
		var fire := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(206,192)*site.y
		var flame := ShaderMaterial.new()
		flame.shader = preload("res://combat/view/crimson_fire.gdshader")
		flame.set_shader_parameter("seed",site.x)
		surfaces.append(flame)
		fire.mesh = quad
		fire.material_override = flame
		fire.position = origin+Vector3(32,76,6)*site.y
		span.add_child(fire)
		var lamp := OmniLight3D.new()
		lamp.position = origin+Vector3(0,74,15)
		lamp.light_color = Color("ff8236")
		lamp.omni_range = 225.*site.y+52.
		lamp.omni_attenuation = 0.
		span.add_child(lamp)


func _face(points: PackedVector2Array, color: Color, z := 0.) -> void:
	mesh.set_color(color.srgb_to_linear())
	mesh.set_uv(Vector2(-1,0) if weathered else Vector2.ZERO)
	for i in range(2,points.size()):
		for p in [points[0],points[i-1],points[i]]:
			mesh.add_vertex(origin+Vector3(p.x,p.y,z))


func _beam(a: Vector2, b: Vector2, w: float, color: Color, z := 0.) -> void:
	var n := (a-b).orthogonal().normalized()*w*.5
	_face([a+n,b+n,b-n,a-n],color,z)


func _disc(center: Vector2, radius: float, color: Color, z: float) -> void:
	var ring := PackedVector2Array()
	for i in 16:
		ring.append(center+Vector2.RIGHT.rotated(i*TAU/16)*radius)
	_face(ring,color,z)


func _keep() -> void:
	var shade := Color("8c303b")
	origin = Vector3(427,0,-815)
	_face([Vector2(-262,-175),Vector2(-153,25),Vector2(147,25),Vector2(251,-175)],shade)
	for i in 9:
		var x := i*34.-136.
		var h := 43.+rng.randf_range(-12,17)+62.*exp(-absf(x)*.025)
		var peak := Vector2(x,h)
		_beam(Vector2(x,-9),peak,27,shade)
		_beam(peak-Vector2(12,0),peak+Vector2(12,0),9,shade)
		if i%3:
			_face([peak-Vector2(18,0),peak+Vector2(18,0),peak+Vector2(0,32)],shade)
		else:
			for j in 3:
				_beam(peak+Vector2(j*10-10,0),peak+Vector2(j*10-10,10),6,shade)
		for j in 2:
			var slit := peak+Vector2(j*9-5,-15)
			_beam(slit,slit+Vector2.UP*8,2,Color("ffaf54"),1)


func _colossus() -> void:
	# A toppled, half-buried helmet, with a broken crest and a split visor.
	origin = Vector3(206,7,-626)
	var bronze := Color("753238")
	var dark := Color("391c29")
	_disc(Vector2.ZERO,105,bronze,0)
	_disc(Vector2(-9,-4),100,dark,1)
	_face([Vector2(-75,59),Vector2(-24,97),Vector2(80,55),Vector2(-14,60)],Color("592633"),2)
	for i in 11:
		var a := Vector2.RIGHT.rotated(.6+i*.15)
		var b := a.rotated(.148)
		var h := rng.randf_range(132,162)
		_face([a*99,b*99,b*h,a*(h+5)],Color("652033"),-3)
		_beam(a*99,b*99,12,bronze,3)
	_beam(Vector2(-95,53),Vector2(24,21),14,bronze,4)
	_beam(Vector2(24,21),Vector2(97,9),14,bronze,4)
	_beam(Vector2(24,21),Vector2(44,94),13,bronze,4)
	_beam(Vector2(24,21),Vector2(44,94),2,TARNISH,5)
	_beam(Vector2(33,84),Vector2(17,69),3,dark,6)
	_beam(Vector2(17,69),Vector2(21,59),2,dark,6)
	_beam(Vector2(24,24),Vector2(10,-44),18,bronze,5)
	_beam(Vector2(-87,32),Vector2(17,6),11,Color("1e1421"),5)
	_face([Vector2(-78,22),Vector2(-21,6),Vector2(-46,-57),Vector2(-85,-45)],bronze,6)
	for i in 7:
		if i!=2:
			_disc(Vector2(-82+i*16,50-i*4.4),2.3,TARNISH,7)


func _trebuchet() -> void:
	origin = Vector3(1026,-14,-656)
	var wood := Color("43202a")
	var pivot := Vector2(0,85)
	var arm := Vector2(-115,145)
	_beam(Vector2(-90,14),Vector2(94,14),13,wood)
	for side in [-1,1]:
		_beam(Vector2(side*64,14),pivot,10,wood)
		var wheel := Vector2(side*64,10)
		_disc(wheel,24,wood,1)
		_disc(wheel,17,Color("673034"),2)
		for i in 4:
			if side==1 and i==2:
				continue
			var r := Vector2.RIGHT.rotated(i*PI/4)*19
			_beam(wheel-r,wheel+r,3,wood,3)
	_beam(arm,Vector2(68,50),9,wood,2)
	_beam(Vector2(61,54),Vector2(61,25),30,wood,2)
	_beam(arm,Vector2(-88,15),2,wood)
	_beam(arm,Vector2(-56,17),2,wood)
	_disc(pivot,10,IRON,4)


func _standard(x: float, height: float) -> void:
	origin = Vector3(x,0,-517)
	_beam(Vector2.ZERO,Vector2(0,height+7),4,IRON)
	_face([Vector2(-5,height+5),Vector2(0,height+22),Vector2(5,height+5)],TARNISH,1)
	for row in 10:
		for col in 14:
			mesh.set_color((TARNISH if row in [1,8] or (col==4 and row in [3,4,5,6]) or (row==4 and col in [3,5]) else RED).srgb_to_linear())
			for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var u: float = (col+corner.x)/14.
				var v: float = (row+corner.y)/10.
				var end := 88.-26.*absf(sin(v*14.))-v*12.
				mesh.set_uv(Vector2(u,x))
				mesh.add_vertex(origin+Vector3(79.*u+(end-79.)*pow(u,5),height-v*47.,2))


func _bank_depth(x: float, near: bool) -> float:
	var phase := x*TAU/GROUND_TRAVEL
	return (673. if near else -498.)+22.*sin(phase*4.)+13.*sin(phase*9.)


func _debris(near: bool) -> void:
	var dirt := Color("1b1220") if near else Color("46202a")
	var previous := Vector3(0,9,_bank_depth(0,near))
	for i in 105:
		var x := (i+1)*GROUND_TRAVEL/105.
		origin = Vector3(x,0,_bank_depth(x,near))
		var h := rng.randf_range(2,18)
		var crest := origin+Vector3.UP*(9. if i==104 else h)
		var foot := Vector3(x,-240 if near else 0,crest.z+18.)
		var last_foot := Vector3(previous.x,foot.y,previous.z+18.)
		mesh.set_uv(Vector2.ZERO)
		mesh.set_color(dirt.srgb_to_linear())
		for point in [previous,crest,foot,previous,foot,last_foot]:
			mesh.add_vertex(point)
		previous = crest
		for j in 7:
			var blade := Vector2(rng.randf_range(-16,16),h+rng.randf_range(2,24))
			_face([Vector2(-2,h-6),Vector2(2,h-6),blade],dirt.lerp(GOLD,rng.randf_range(0,.28)),2)
	weathered = true
	var metal := Color("594042") if near else Color("814637")
	for x in ([145,1002] if near else [403,791]):
		origin = Vector3(x,-7,_bank_depth(x,near)+12.)
		var axis := Vector2.DOWN.rotated(rng.randf_range(-.68,.68))
		var guard := axis*rng.randf_range(29,51)
		var side := axis.orthogonal()
		_beam(Vector2.ZERO,guard,6,metal.lerp(dirt,.42))
		_beam(side*2,guard*.54+side*2,1.2,metal,1)
		_beam(guard*.72+side*2,guard+side*2,1.2,metal,1)
		_beam(guard-side*10,guard,3.5,metal,2)
		_beam(guard,guard+side*(4 if x%2 else 10)-axis*2,3,metal,2)
		_beam(guard,guard+axis*16,4,dirt.lightened(.06),1)
		if x%2:
			_disc(guard+axis*16,3,metal,2)
	for x in ([189,735,1188] if near else [328,838]):
		origin = Vector3(x,6,_bank_depth(x,near)+11.)
		_shield(dirt,metal)
	weathered = false
	for x in ([51,361,555,910,1252] if near else [85,249,511,767,965,1218]):
		var base_z := _bank_depth(x,near)+15.
		for j in 9:
			var offset := rng.randf_range(-74,74)
			origin = Vector3(x+offset,0,base_z+rng.randf_range(0,28))
			_rock(rng.randf_range(13,37)*(1.-absf(offset)/130.),near)
	if near:
		origin = Vector3(431,0,679)
		_tree(69,-1)
		origin = Vector3(1122,0,691)
		_tree(76,1)
	else:
		for tree: Vector2 in [Vector2(108,134),Vector2(459,93),Vector2(887,121),Vector2(1241,164)]:
			origin = Vector3(tree.x,0,_bank_depth(tree.x,false))
			_tree(tree.y,1 if tree.x<640 else -1)


func _shield(dirt: Color, metal: Color) -> void:
	# Broken rim segments expose the splintered boards underneath.
	var wood := dirt.lerp(Color("8c3730"),.36)
	var split := 3+int(origin.x)%5
	for i in 20:
		var a := Vector2.RIGHT.rotated(i*TAU/20.)
		var b := a.rotated(TAU/20.)
		var r := 22.+sin(i*7.+origin.x)
		_face([Vector2.ZERO,a*r,b*(13. if i==split else r)],wood,3)
		if i!=split and i!=split+1 and i!=split-3:
			_face([a*20,b*20,b*(r+1),a*(r+1)],metal,4)
	var crack := Vector2.RIGHT.rotated(split*TAU/20.)
	_beam(crack*20,crack*11+Vector2(3,0),2,dirt,5)
	_beam(crack*11+Vector2(3,0),crack*4,1.5,dirt,5)
	_disc(Vector2.ZERO,6,metal.lerp(dirt,.25),6)


func _ground_cover() -> void:
	# Independent scatter so tuning a patch leaves the skyline and banks unchanged.
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 871
	for patch: Vector2 in [
		Vector2(36,-310),Vector2(252,-392),Vector2(552,-248),Vector2(789,-412),
		Vector2(1008,-306),Vector2(1190,-126),Vector2(165,202),Vector2(373,477),
		Vector2(646,327),Vector2(883,482),Vector2(1128,275),Vector2(32,531)
	]:
		var spread := scatter.randf_range(38,91)
		for i in 19:
			var offset := Vector2.from_angle(scatter.randf()*TAU)*scatter.randf_range(.1,1.)
			var p := patch+offset*Vector2(spread,108)
			origin = Vector3(p.x,0,p.y)
			var height := scatter.randf_range(7,19)*(1.-.52*offset.length())
			for j in 7:
				var root := Vector2(scatter.randf_range(-7,7),0)
				var tip := root+Vector2(scatter.randf_range(-8,11),height*scatter.randf_range(.38,1.))
				var tint := Color("291922").lerp(Color("a35b32"),scatter.randf()*.72)
				_face([root-Vector2.RIGHT,root+Vector2.RIGHT,tip],tint,j*.15)
	for i in 65:
		var x := scatter.randf_range(0,GROUND_TRAVEL)
		var z := scatter.randf_range(-452,560)
		var radius := scatter.randf_range(4.,11.)*lerpf(.55,1.,smoothstep(60.,340.,absf(z)))
		for j in scatter.randi_range(2,5):
			origin = Vector3(x+scatter.randf_range(-23,23),.25,z+scatter.randf_range(-27,27))
			_pebble(radius)
			radius *= .68


func _pebble(r: float) -> void:
	# A low, faceted stone with a dark footprint and a sunset-facing bevel.
	r *= .86+.21*sin(origin.z)
	var h := r*(.73+.25*cos(origin.x))
	var left := Vector2(-r,0)
	var right := Vector2(r,0)
	var a := Vector2(-r*.53,h*.69)
	var b := Vector2(r*.41,h*.83)
	var split := Vector2(r*.21,h*.44)
	mesh.set_uv(Vector2.ZERO)
	mesh.set_color(Color("291923").srgb_to_linear())
	for v in [Vector3.LEFT,Vector3(-.7,0,.9),Vector3.RIGHT,Vector3.RIGHT,Vector3(-.7,0,.9),Vector3(.75,0,.9)]:
		mesh.add_vertex(origin+v*r)
	_face([left,a,b,split],Color("96604a"))
	_face([left,split,Vector2.ZERO],Color("55333a"))
	_face([Vector2.ZERO,split,b,right],Color("382332"))


func _rock(r: float, near: bool) -> void:
	var dark := Color("211523") if near else Color("40212a")
	var rim := Color("714136") if near else Color("ac6040")
	var h := r*rng.randf_range(.58,1.38)
	var a := Vector2(-r,-7)
	var b := Vector2(-r*.76,h*.68)
	var c := Vector2(-r*.32,h)
	var d := Vector2(r*.65,h*.81)
	var e := Vector2(r,-7)
	var f := Vector2(r*.19,h*.53)
	_face([a,b,f,Vector2(0,-7)],dark)
	_face([b,c,d,f],rim.lerp(dark,rng.randf_range(.24,.67)))
	_face([Vector2(0,-7),f,d,e],dark.lightened(.055))
	_beam(c,d,1.3,rim,.5)


func _tree(height: float, direction: int) -> void:
	var bark := Color("211520")
	var start := Vector2(0,-5)
	for i in 5:
		var tip := start+Vector2(direction*rng.randf_range(-.11,.16),.21)*height
		var w := height*(.066-.011*i)
		var side := Vector2.RIGHT*w
		_face([start-side,start+side,tip+side*.84,tip-side*.84],bark)
		_beam(start+side,tip+side*.84,1.4,Color("87432e"),1)
		if i>0 and i<4:
			var sign_x := direction*(1 if i%2 else -1)
			var joint := tip+Vector2(sign_x*.19,.09)*height
			var end := joint+Vector2(sign_x*.058,rng.randf_range(.12,.29))*height
			_beam(tip,joint,w,bark)
			_face([joint-Vector2.RIGHT*w*.58,joint+Vector2.RIGHT*w*.58,end],bark)
			_beam(joint.lerp(end,.38),joint+Vector2(sign_x*.14,.1)*height,1.8,bark)
		if i==4:
			_face([tip-side,tip+side,tip+Vector2(direction*.06,.11)*height],bark)
		start = tip


func draw_ambient(canvas: Node2D, clock: float) -> void:
	for i in 12:
		var x := fposmod(107.+i*43.+clock*27.-horizon_offset,1460.)-90.
		var p := Vector2(x,144.+32.*sin(i*2.7+clock*.53))
		for side in [-1,1]:
			var wing := Vector2(side*5.,sin(clock*4.8+i)*3.-1.)
			canvas.draw_line(p,p+wing,Color("421e2c"),1.6,true)
	var camera := get_viewport().get_camera_3d()
	var pixels := get_viewport().get_visible_rect().size
	var scale_factor := camera.size/pixels.y
	for lamp in lamps:
		var source := lamp.global_position-Vector3.UP*54.
		var pixel := camera.unproject_position(source)
		if pixel.x < -240./scale_factor or pixel.x > pixels.x+40./scale_factor:
			continue
		var base := (pixel-pixels*.5)*scale_factor+Vector2(640,356)
		var seed := fposmod(lamp.position.x,GROUND_TRAVEL)
		for i in 22:
			var age := fposmod(clock*(.31+.039*(i%6))+seed*.47+i*.618,1.)
			var phase := age*9.+seed+i*2.4
			var gust := 1.+.24*sin(clock*1.6+i*.34)
			var drift := age*(44.+age*103.)*gust
			var rise := (1.-pow(1.-age,2.))*(65.+(i%7)*16.)
			var point := base+Vector2(drift+sin(phase)*13.,-rise+cos(phase)*7.)
			var tint := Color(1.,.84-.48*age,.19,sin(PI*age))
			canvas.glow(point,6.,tint,tint.a*.42)
			canvas.draw_line(point,point+Vector2(2.+age*3.,-3.+age*4.),tint,1.6,true)
