extends "res://combat/view/arena_scenery.gd"

enum Kind { ROCK, SNOW, ICE, WOOD, NEEDLES, IRON, FIRE, CLOTH, GRASS, PEAK }
const PITCH := .30
const COS_PITCH := .9539392
const VIEW_Y := 280.+98.*COS_PITCH
const SLATE := Color("444b55")
const POWDER := Color("abbccd")
const TIMBER := Color("594438")
const IRON := Color("322e30")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var terrain := FastNoiseLite.new()
var walked := 0.


func build() -> void:
	terrain.seed = 1908
	terrain.frequency = .027
	terrain.fractal_octaves = 4
	_begin(1620)
	_range(-1630.,true)
	_finish("High summits",32.)
	_begin(441)
	_range(-1260.,false)
	_finish("Ravine",115.)
	_begin(870)
	_cliffs()
	_finish("Icefall",640.)
	_begin(208)
	_verge()
	bank = _finish("Pass markers",GROUND_TRAVEL)
	_snowbank()
	_begin(147)
	for x in [18.,74.,1213.,1261.]:
		_grass(Vector3(x,-2,609.),31.)
	for i in 65:
		var x := rng.randf()*GROUND_TRAVEL
		_stone(Vector3(x,-8,648.+29.*sin(x*.02)),Vector3(54.,16.,43.),POWDER,Kind.SNOW)
	_finish("Snow lip",1510.).foreground = true
	# Depth-test the vapour against the peaks, walls and roadside geometry.
	_fog("Summit clouds",1320.,64.,111.,59.,.34)
	_fog("Ravine mist",945.,201.,189.,88.,.62)
	_fog("Cliff wisps",537.,516.,192.,66.,.26)


func _fog(title: String, depth: float, speed: float, height: float, spread: float, opacity: float) -> void:
	var plane := MeshInstance3D.new()
	plane.name = title
	var quad := QuadMesh.new()
	quad.size = Vector2(4096.,spread*2.)
	plane.mesh = quad
	plane.rotation.x = -asin(PITCH)
	plane.position = Vector3(640,98,0)+plane.basis.y*(280.-height)-plane.basis.z*depth
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fog := ShaderMaterial.new()
	fog.shader = preload("res://combat/view/frostveil_fog.gdshader")
	fog.set_shader_parameter("travel_speed",speed)
	fog.set_shader_parameter("opacity",opacity)
	plane.material_override = fog
	surfaces.append(fog)
	add_child(plane)


func _begin(seed_value: int) -> void:
	rng.seed = seed_value
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(title: String, speed: float) -> Layer:
	var span := Layer.new()
	span.name = title
	span.travel_per_fight = speed
	add_child(span)
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://combat/view/frostveil_rock.gdshader")
	surfaces.append(surface)
	var model := MeshInstance3D.new()
	model.mesh = mesh.commit()
	model.material_override = surface
	span.add_child(model)
	mesh.clear()
	return span


func scroll(stage: float) -> void:
	super.scroll(stage)
	walked = stage
	for material in surfaces:
		material.set_shader_parameter("stage",stage)


# Use the arena projection to place silhouettes, then generate full depth.
func _height(y: float, z: float) -> float:
	return (VIEW_Y+PITCH*z-y)/COS_PITCH


func _tri(a: Vector3,b: Vector3,c: Vector3,tint: Color,kind: Kind) -> void:
	mesh.set_color(tint)
	mesh.set_uv2(Vector2(kind,32.))
	mesh.add_vertex(a)
	mesh.add_vertex(b)
	mesh.add_vertex(c)


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,kind: Kind) -> void:
	_tri(a,b,c,tint,kind)
	_tri(a,c,d,tint,kind)


func _range(z: float, far: bool) -> void:
	# Steep ribs of broken rock descend from a periodic skyline. Sample the
	# noise on a cylinder so both ends meet during the walking transition.
	var previous := PackedVector3Array()
	var tint := Color("556578") if far else Color("39475b")
	for j in 25:
		var row := PackedVector3Array()
		var t := j/24.
		for i in 161:
			var x := i*8.
			var angle := TAU*x/GROUND_TRAVEL
			var n := terrain.get_noise_3d(204.*cos(angle),204.*sin(angle),t*90.)
			var main := absf(wrapf(x-(1010. if far else 1170.)+t*33.,-640.,640.))
			var second := absf(wrapf(x-444.-t*42.,-640.,640.))
			var y := minf(minf(main*.69,second*.55),100.)
			y += (47. if far else 116.)+23.*n+11.*sin(9.*angle+t*3.)+207.*t
			var depth := z+225.*t+34.*n
			row.append(Vector3(x,_height(y,depth),depth))
			if i and j:
				_quad(previous[i-1],previous[i],row[i],row[i-1],tint,Kind.PEAK)
		previous = row


func _rod(a: Vector3,b: Vector3,r: float,end: float,tint: Color,kind := Kind.WOOD,sides := 8) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z)<.92 else Vector3.UP).normalized()
	var v := u.cross(axis)
	for i in sides:
		var angle := TAU*i/sides
		var next := TAU*(i+1)/sides
		var n := u*cos(angle)+v*sin(angle)
		var m := u*cos(next)+v*sin(next)
		_quad(a+n*r,a+m*r,b+m*end,b+n*end,tint,kind)
		if end > .1:
			_tri(b,b+m*end,b+n*end,tint,kind)


func _stone(center: Vector3, size: Vector3, tint: Color, kind := Kind.ROCK) -> void:
	var start := rng.randf()*TAU
	var prev := PackedVector3Array()
	for j in 5:
		var line := PackedVector3Array()
		var v := PI*j/4.
		for i in 8:
			var a := start+TAU*i/8.
			var n := Vector3(cos(a)*sin(v),cos(v),sin(a)*sin(v))
			line.append(center+size*n*rng.randf_range(.84,1.14))
		if j:
			for i in 8:
				_quad(prev[i-1],prev[i],line[i],line[i-1],tint,kind)
		prev = line


func _cliffs() -> void:
	# Tall split slabs at the left, then a tapering saddle and the right buttress.
	for i in range(-3,23):
		var x := i*35.
		var top := -165.+maxf(0.,x-563.)*1.48+24.*sin(x*.039)
		_slab(x,top,-851.+rng.randf_range(-34.,34.),rng.randf_range(38.,69.),rng.randf_range(-92.,-28.))
	for i in 5:
		_slab(1151.+i*29.,-53.-i*17.,-832.+i*7.,53.,85.)
	# Offset outcrops, with a few windswept trees anchored on the snow line.
	for i in 19:
		var x := 7.+i*39.
		var top := 13.+x*.23+24.*sin(x*.015)+rng.randf_range(-12.,12.)
		if i == 5:
			top = 78.
		var z := rng.randf_range(-723.,-650.)
		var w := rng.randf_range(33.,61.)
		_slab(x,top,z,w,-57.+23.*sin(i*1.57))
		if i in [5,14,17]:
			_pine(Vector3(x,_height(top,z)+4.,z),.78 if i == 17 else 1.)
	for i in 4:
		_slab(1175.+i*32.,134.-i*31.,-676.,46.,49.)


func _slab(x: float, y: float, z: float, r: float, lean: float) -> void:
	var crown := Vector3(x,_height(y,z),z)
	var tint := SLATE.lerp(Color("222833"),rng.randf())
	var lip := PackedVector3Array()
	for i in 9:
		var a := i*TAU/9.
		lip.append(crown+Vector3(r*cos(a),rng.randf_range(-12.,12.)-r*cos(a)*.21,r*sin(a)*.85))
	# Stagger the fracture planes. A projecting course over a recessed
	# course makes a shelf, with the same lean as the enclosing rock.
	var prev := lip
	var drop := 0.
	while drop < crown.y+236.:
		var line := PackedVector3Array()
		drop += rng.randf_range(21.,62.)
		var t := minf(1.,drop/(crown.y+236.))
		var ledge := rng.randf_range(-13.,16.)
		for i in lip.size():
			var p := lip[i]
			p.y = lerpf(p.y,-236.,t)
			p.x += -t*lean+terrain.get_noise_2d(p.x,p.y)*12.
			p.z += t*27.+ledge+terrain.get_noise_2d(p.y,p.x)*21.
			line.append(p)
		mesh.set_color(tint)
		for i in lip.size():
			_wall_face(prev[i-1],prev[i],line[i],line[i-1],lip[i-1].y,lip[i].y)
		prev = line
	if y > -50.:
		_snow_cap(crown,lip,r)


func _snow_cap(crown: Vector3, lip: PackedVector3Array, radius: float) -> void:
	# Round the polygonal rim, following the rock beneath it. On steep
	# edges the cap thins out; sheltered pockets retain a deeper cornice.
	var rim := PackedVector3Array()
	var depths := PackedFloat32Array()
	var count := lip.size()
	for i in count:
		var a := lip[i]
		var b := lip[(i+1)%count]
		var slope := absf(a.y-b.y)/maxf(1.,Vector2(a.x-b.x,a.z-b.z).length())
		for k in 4:
			var p := a.cubic_interpolate(b,lip[i-1],lip[(i+2)%count],k*.25)
			var lee := (p.x-crown.x)/radius
			var drift := terrain.get_noise_2d(p.x,p.z)*.81+.19*lee
			var depth := clampf(.71+drift-.68*slope,.08,1.38)*radius*.21
			rim.append(p)
			depths.append(depth)
	var prev := PackedVector3Array()
	var top := crown+Vector3.UP*(radius*.205)
	# Each pair controls the radial extent and height of a ring.
	for ring: Vector2 in [Vector2(.81,-.65),Vector2(1.,-.26),Vector2(1.,.12),
			Vector2(.94,.59),Vector2(.75,.93),Vector2(.44,1.)]:
		var row := PackedVector3Array()
		for i in rim.size():
			var p := rim[i]
			var d := depths[i]
			var radial := Vector3(p.x-crown.x,0.,p.z-crown.z).normalized()
			var q := p+radial*d*.39+Vector3.UP*d*ring.y
			row.append(top.lerp(q,ring.x))
		if not prev.is_empty():
			for i in row.size():
				_quad(prev[i-1],prev[i],row[i],row[i-1],POWDER,Kind.SNOW)
		prev = row
	for i in rim.size():
		_tri(prev[i-1],prev[i],top,POWDER,Kind.SNOW)
		if rim[i].z > crown.z and depths[i]>5. and rng.randf()<.22:
			var dir := Vector3(rim[i].x-crown.x,0.,rim[i].z-crown.z).normalized()
			var start := rim[i]+dir*depths[i]*.32
			var h := rng.randf_range(9.,39.)
			for j in rng.randi_range(2,5):
				var tip := start+Vector3.RIGHT*(j*3.)
				_rod(tip,tip-Vector3.UP*h,h*.065,.08,Color("96b1c9"),Kind.ICE,5)
				h *= .72


func _wall_face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,left: float,right: float) -> void:
	for p: Vector3 in [a,b,c,a,c,d]:
		var top := left if p == a or p == d else right
		mesh.set_uv2(Vector2(Kind.ROCK,top-p.y))
		mesh.add_vertex(p)


func _pine(base: Vector3, s: float) -> void:
	var trunk := Color("30272a")
	var bend := base+Vector3(17,30,0)*s
	var fork := base+Vector3(-8,52,3)*s
	_rod(base,bend,7.*s,5.*s,trunk)
	_rod(bend,fork,5.*s,3.*s,trunk)
	for i in 6:
		var side := -1. if i%2 else 1.
		var at := bend.lerp(fork,i/5.)
		var end := at+Vector3(rng.randf_range(16.,41.)*side,i*4.+6.,rng.randf_range(-14.,14.))*s
		var joint := at.lerp(end,.47)+Vector3.UP*8.
		_rod(at,joint,3.*s,2.*s,trunk)
		_rod(joint,end,2.*s,.7,trunk)
		for j in 5:
			var p := end+Vector3(rng.randf_range(-14.,14.),rng.randf_range(-4.,8.),rng.randf_range(-8.,8.))*s
			_stone(p,Vector3(11,6,9)*s,Color("152b2d"),Kind.NEEDLES)
			_stone(p+Vector3.UP*4.*s,Vector3(9,2,7)*s,POWDER,Kind.SNOW)


func _lantern(p: Vector3,s: float) -> void:
	_rod(p+Vector3.UP*21*s,p+Vector3.UP*11*s,3.*s,16.*s,IRON,Kind.IRON)
	_rod(p-Vector3.UP*12*s,p+Vector3.UP*11*s,10.*s,11.*s,Color.WHITE,Kind.FIRE)
	_rod(p-Vector3.UP*11*s,p-Vector3.UP*16*s,14.*s,9.*s,IRON,Kind.IRON)
	for i in 6:
		var d := Vector3(cos(i*TAU/6.),0,sin(i*TAU/6.))
		_rod(p+(d*10.-Vector3.UP*13.)*s,p+(d*12.+Vector3.UP*12.)*s,1.4*s,1.4*s,IRON,Kind.IRON,5)
	_stone(p+Vector3.UP*18.*s,Vector3(7,3,8)*s,POWDER,Kind.SNOW)


func _rail(a: Vector3,b: Vector3,r: float) -> void:
	_rod(a,b,r,r*.86,TIMBER)
	_rod(a+Vector3.UP*r,b+Vector3.UP*r,r*.44,r*.31,POWDER,Kind.SNOW)


func _markers() -> void:
	var post := Vector3(102,0,-397)
	_rod(post,post+Vector3(-4,203,0),9.,6.,TIMBER)
	_rail(post+Vector3(-34,177,0),post+Vector3(79,189,0),7.)
	_rod(post+Vector3(0,139,0),post+Vector3(38,185,0),4.,4.,TIMBER)
	for j in 4:
		var tie := post+Vector3(-4,172+5*j,0)
		_rod(tie,tie+Vector3.UP*3.,11.,11.,Color("947451"))
	_rod(Vector3(166,159,-397),Vector3(166,189,-397),1.4,1.4,IRON,Kind.IRON)
	_lantern(Vector3(166,142,-397),1.)
	for i in 3:
		var a := Vector3(192+92*i,-4,-401)
		_rod(a,a+Vector3(8,55-14*i,0),6.,5.,TIMBER)
	for i in 2:
		_rail(Vector3(195,32-i*16,-393),Vector3(294,22-i*14,-393),4.6)
	_rail(Vector3(293,22,-393),Vector3(384,-5,-390),4.)
	_lantern(Vector3(1115,26,-394),.66)
	_stone(Vector3(1115,6,-394),Vector3(22,9,19),SLATE)
	var cairn := Vector3(1178,1,-402)
	for i in 7:
		var r := 39.-4.1*i
		var at := cairn+Vector3(rng.randf_range(-6.,6.),i*14.,0.)
		_stone(at,Vector3(r,11,r*.84),SLATE)
		_stone(at+Vector3.UP*8.,Vector3(r*.88,5,r*.77),POWDER,Kind.SNOW)
	var scarf := Color("7b3230")
	_rod(cairn+Vector3.UP*50,cairn+Vector3.UP*61,33.,32.,scarf,Kind.CLOTH)
	for j in 2:
		var p := cairn+Vector3(-16,57,30)
		for i in 15:
			var next := p+Vector3(7.,-1.6-j*.95,0.)
			_quad(p,p+Vector3.UP*(9.-i*.36),next+Vector3.UP*(8.64-i*.36),next,scarf,Kind.CLOTH)
			p = next


func _grass(at: Vector3, height: float) -> void:
	for j in 13:
		var p := at+Vector3(rng.randf_range(-13.,13.),0,rng.randf_range(-8.,8.))
		var tip := p+Vector3(rng.randf_range(-5.,23.),height*rng.randf_range(.37,1.21),0)
		_tri(p-Vector3.RIGHT,p+Vector3.RIGHT,tip,Color("86745d"),Kind.GRASS)


func _snowbank() -> void:
	# A continuous rolling crest joins across the travel seam. The long
	# downslope buries the feet of the posts and the leeward side of rocks.
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 44
	const COLUMNS := 320
	for i in COLUMNS+1:
		var x := i*GROUND_TRAVEL/COLUMNS
		var angle := TAU*x/GROUND_TRAVEL
		var p := Vector2.from_angle(angle)*204.
		var crest := -435.+16.*sin(angle*9.)+15.*terrain.get_noise_2dv(p)
		var height := 12.+5.*sin(angle*6.)+7.*terrain.get_noise_2dv(p*2.)
		# The rear ridge hides the straight end of the court. Vary both
		# depth and elevation so the silhouette breaks up in projection.
		var ridge := -477.+18.*sin(angle*3.)+20.*terrain.get_noise_2dv(p*.5)
		var rise := 20.+9.*cos(angle*3.-1.)+7.*sin(angle*5.)
		rise = maxf(10.,rise+15.*terrain.get_noise_2dv(p*.55)+5.*terrain.get_noise_2dv(p*1.6))
		var shelter := 0.
		for post in [102.,192.,284.,376.,1178.]:
			var dx := wrapf(x-post,-640.,640.)
			shelter += exp(-absf(dx)*(.024 if dx>0. else .075))
		for j in ROWS:
			var z := -575.+j*7.
			var t := (z-crest)/(35. if z<crest else 68.)
			var y := height*exp(-t*t)+10.*shelter*exp(-pow((z+394.)/36.,2.))
			y += rise*exp(-pow((z-ridge)/48.,2.))
			# Roll the far edge down behind the crest, below the sightline.
			y -= 51.*(1.-smoothstep(-575.,-516.,z))
			y += 2.*terrain.get_noise_3d(p.x,p.y,z)-2.
			mesh.add_vertex(Vector3(x,y,z))
			if i and j:
				var k := i*ROWS+j
				for index in [k-ROWS-1,k-1,k,k-ROWS-1,k,k-ROWS]:
					mesh.add_index(index)
	mesh.generate_normals()
	var drift := MeshInstance3D.new()
	drift.name = "Roadside drift"
	drift.mesh = mesh.commit()
	mesh.clear()
	var snow := ShaderMaterial.new()
	snow.shader = preload("res://combat/view/frostveil_snow.gdshader")
	snow.set_shader_parameter("roadside",true)
	drift.material_override = snow
	surfaces.append(snow)
	bank.add_child(drift)


func _verge() -> void:
	for i in 54:
		_grass(Vector3(rng.randf()*GROUND_TRAVEL,1.,rng.randf_range(-439.,-372.)),rng.randf_range(11.,24.))
	for x in [41.,66.,421.,817.,896.,1060.,1220.,1263.]:
		var p := Vector3(x,0,-392)
		var r := rng.randf_range(14.,32.)
		_stone(p,Vector3(r,r*.69,r*.9),SLATE)
		_stone(p+Vector3.UP*r*.53,Vector3(r*.82,r*.28,r*.82),POWDER,Kind.SNOW)
	for i in 27:
		var p := Vector3(rng.randf()*1280.,-.35,rng.randf_range(-375.,510.))
		if i<18:
			p.z = -355. if i%2 else 350.+i*6.
		for j in rng.randi_range(3,9):
			var r := rng.randf_range(1.,7.)
			_stone(p+Vector3(rng.randfn(0.,14.),0.,rng.randfn(0.,11.)),Vector3(r*1.4,r*.76,r),SLATE)
	_markers()
	# Broken rock shoulders emerge through the deeper drifts behind the props.
	for center in [52.,344.,495.,746.,1015.,1232.]:
		var radius := rng.randf_range(24.,47.)
		for i in 5:
			var r := radius*rng.randf_range(.42,1.)
			var p := Vector3(center+rng.randfn(0.,31.),12.,rng.randf_range(-488.,-450.))
			_stone(p,Vector3(r*1.26,r*.83,r),SLATE)


# Drift with the camera during walks; the battle clock freezes every flake on pause.
func _snowfall(canvas: Node2D,clock: float,count: int,depth: float) -> void:
	var width := 1280.+2.*canvas.position.x
	var wind := clock*27.+8.*sin(clock*1.47)
	for i in roundi(count*particle_density):
		var phase := i*2.399+clock
		var t := fposmod(i*.618+clock*(.062+.004*(i%9))*depth,1.)
		var u := i*191.33+depth*(wind+sin(phase)*9.-walked*570.)
		var p := Vector2(fposmod(u,width)-canvas.position.x,70.+t*574.)
		var opacity := (.53+.27*sin(phase*.71))*sin(t*PI)
		var r := depth*(.76+.19*(i%4))
		canvas.draw_line(p,p+Vector2(1.45,1.35)*r,Color(.85,.93,1.,opacity),r,true)
		if depth > 1.:
			canvas.glow(p,3.*r,Color("c9e2ff"),opacity*.22)


func draw_ambient(canvas: Node2D,clock: float) -> void:
	_snowfall(canvas,clock,265,.91)


func draw_foreground(canvas: Node2D,clock: float) -> void:
	_snowfall(canvas,clock,45,1.86)
