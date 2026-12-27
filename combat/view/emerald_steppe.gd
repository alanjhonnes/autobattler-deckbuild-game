extends "res://combat/view/arena_scenery.gd"

# The plant shader uses UV.x for the surface, UV.y for wind displacement
# and UV2 for the local coordinates of a bough or a cluster of leaves.
enum Kind { HILL, GROVE, BARK, CROWN, BLADE, FLOWER, STONE, SPIKE, SHADOW }
const OAK_SPAN := 2048.
const CORNERS := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
var random := RandomNumberGenerator.new()
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var tags := PackedVector2Array()
var coords := PackedVector2Array()
var indices := PackedInt32Array()


func build() -> void:
	var plants := ShaderMaterial.new()
	plants.shader = preload("res://combat/view/steppe_plants.gdshader")
	surfaces.append(plants)
	random.seed = 731
	_pasture(true)
	_finish_layer("Pasture",32.)
	random.seed = 216
	_pasture(false)
	_oak()
	_finish_layer("Oak",OAK_SPAN/20.).repeat_width = OAK_SPAN
	random.seed = 512
	_meadow()
	random.seed = 319
	var outcrops := [Vector3(53,47,-490),Vector3(860,34,-505),Vector3(1160,61,-484)]
	for site: Vector3 in outcrops:
		_stones(site,true)
	for site: Vector3 in outcrops:
		for i in 65:
			var at := Vector3(site.x+random.randf_range(-1.2,1.2)*site.y,0,site.z+site.y*.8+random.randf_range(0,12))
			_blade(at,random.randf_range(4.,15.),1.2,Color("9ba839"))
	bank = _finish_layer("Meadow",GROUND_TRAVEL)
	random.seed = 876
	_verge()
	_finish_layer("Wildflowers",1504.,true)


func _finish_layer(title: String, speed: float, near := false) -> Layer:
	var span := Layer.new()
	span.name = title
	span.travel_per_fight = speed
	span.foreground = near
	add_child(span)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = tags
	arrays[Mesh.ARRAY_TEX_UV2] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	var props := MeshInstance3D.new()
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	props.mesh = geometry
	props.material_override = surfaces[0]
	span.add_child(props)
	vertices.clear()
	colors.clear()
	tags.clear()
	coords.clear()
	indices.clear()
	return span


func _point(at: Vector3, color: Color, kind: Kind, wind := 0., uv := Vector2.ZERO) -> void:
	vertices.append(at)
	colors.append(color)
	tags.append(Vector2(kind,wind))
	coords.append(uv)


func _quad() -> void:
	var i := vertices.size()-4
	indices.append_array(PackedInt32Array([i,i+1,i+2,i,i+2,i+3]))


func _height(x: float, distant: bool) -> float:
	var a := TAU*x/(GROUND_TRAVEL if distant else OAK_SPAN)
	if distant:
		return -5.+10.*sin(2.*a)+5.*cos(a*3.)+1.4*sin(a*11.)
	return -27.+38.*pow(.5+.5*cos(a-.34),12.)+6.*sin(5.*a)+.8*sin(a*19.)


func _pasture(distant: bool) -> void:
	var z := -676. if distant else -625.
	var width := GROUND_TRAVEL if distant else OAK_SPAN
	for i in int(width/8):
		for k in 4:
			var x := float(i+int(k==1 or k==2))*8.
			var high := k<2
			var angle := x*TAU/width
			var shade := .5+.5*sin(angle*5.+1.)*cos(angle*2.)
			var tint := Color("67996b").lerp(Color("b2cb58"),shade) if distant else Color("79a232").lerp(Color("c1ce44"),shade)
			if not high:
				tint = Color("376c54") if distant else Color("415e26")
			_point(Vector3(x,_height(x,distant) if high else -93.,z),tint,Kind.HILL)
		_quad()
	if distant:
		var depth := z-1.
		for x in [35,274,312,605,645,974,1070,1205]:
			for i in random.randi_range(5,19):
				var u: float = x+random.randf_range(-36,36)
				var size := random.randf_range(2.,9.)
				var tint := Color("305e5c").lerp(Color("628d4c"),random.randf())
				_cluster(Vector3(u,_height(u,true)+size*.5,depth),Vector2(size*.77,size),tint,Kind.GROVE)
				depth -= .04


func _cluster(center: Vector3, radius: Vector2, tint: Color, kind: Kind) -> void:
	for corner in CORNERS:
		var p: Vector2 = corner*radius*1.4
		_point(center+Vector3(p.x,p.y,0),tint,kind,0.,corner*1.4)
	_quad()


func _bough(at: Vector3, path: Array[Vector3]) -> void:
	# Each point carries a 2D offset and the radius of the limb.
	var length := 0.
	for i in path.size():
		var p := path[i]
		var prev := path[maxi(i-1,0)]
		var tangent := path[mini(i+1,path.size()-1)]-prev
		var across := Vector3(tangent.y,-tangent.x,0).normalized()*p.z
		var center := at+Vector3(p.x,p.y,0)
		length += Vector2(p.x-prev.x,p.y-prev.y).length()
		_point(center-across,Color.WHITE,Kind.BARK,0,Vector2(-1,length))
		_point(center+across,Color.WHITE,Kind.BARK,0,Vector2(1,length))
		if i>0:
			var k := vertices.size()-4
			indices.append_array(PackedInt32Array([k,k+1,k+2,k+1,k+3,k+2]))


func _oak() -> void:
	var foot := Vector3(110,_height(110,false)-4,-622)
	_bough(foot,[Vector3(-5,-3,19),Vector3(0,20,12),Vector3(9,41,11),Vector3(4,71,8),Vector3(24,104,3)])
	_bough(foot+Vector3.BACK,[Vector3(-4,26,6),Vector3(-11,10,6),Vector3(-24,2,4),Vector3(-36,-2,1)])
	_bough(foot+Vector3.BACK,[Vector3(7,24,4),Vector3(8,10,5),Vector3(15,4,4),Vector3(32,0,1)])
	_bough(foot,[Vector3(7,38,10),Vector3(31,56,7),Vector3(62,59,5),Vector3(96,78,2)])
	_bough(foot,[Vector3(52,59,4),Vector3(83,52,3),Vector3(109,64,1)])
	_bough(foot,[Vector3(31,58,5),Vector3(49,81,4),Vector3(72,96,2)])
	_bough(foot,[Vector3(1,29,8),Vector3(-18,59,6),Vector3(-43,68,4),Vector3(-66,94,1)])
	_bough(foot,[Vector3(-18,58,6),Vector3(-28,89,3),Vector3(-19,112,1)])
	_bough(foot,[Vector3(9,38,6),Vector3(13,65,5),Vector3(44,102,2)])
	# Separate overlapping leaf cards in depth, including tufts on adjacent limbs.
	var depth := 0.
	for center: Vector3 in [Vector3(-67,80,29),Vector3(-44,101,39),Vector3(7,97,37),
		Vector3(51,98,38),Vector3(90,78,30),Vector3(110,67,21),Vector3(30,123,34),Vector3(-9,125,35),
		Vector3(8,73,16),Vector3(-47,65,15),Vector3(78,59,13)]:
		var at := foot+Vector3(center.x,center.y,-14+depth)
		depth += .05
		var r := center.z
		_cluster(at,Vector2(r,r*.8),Color("99b2bd"),Kind.CROWN)
		for i in 23:
			var offset := Vector2.from_angle(random.randf()*TAU)*r*sqrt(random.randf())
			var radius := random.randf_range(.23,.56)*r
			var light := clampf(.6+offset.y/r*.28+offset.x/r*.2+random.randf_range(-.15,.1),.29,1.)
			var tint := Color(light,light,light)
			var pos := at+Vector3(offset.x,offset.y*.64,15+i*.6)
			_cluster(pos,Vector2(radius,radius*.75),tint,Kind.CROWN)
	for i in 590:
		var x := random.randf_range(1.,300.)
		var at := Vector3(x,_height(x,false)-random.randf_range(3.,22.),-614.)
		_blade(at,random.randf_range(3.,11.),1.15,Color("738732") if x<133. else Color("cadd52"))


func _blade(at: Vector3, height: float, width: float, tint: Color) -> void:
	var lean := height*random.randf_range(-.54,.5)
	var tip := at+Vector3(lean,height,0)
	var root := tint.darkened(.41)
	if height>18.:
		var joint := at+Vector3(lean*.26,height*.59,0)
		var side := Vector3.RIGHT*width*.62
		_point(at-Vector3.RIGHT*width,root,Kind.BLADE)
		_point(at+Vector3.RIGHT*width,root,Kind.BLADE)
		_point(joint+side,tint,Kind.BLADE,height*.1)
		_point(joint-side,tint,Kind.BLADE,height*.1)
		_quad()
		_point(tip,tint.lightened(.19),Kind.BLADE,height*.29)
		var k := vertices.size()-3
		indices.append_array(PackedInt32Array([k,k+1,k+2]))
		return
	_point(at-Vector3.RIGHT*width,root,Kind.BLADE)
	_point(at+Vector3.RIGHT*width,root,Kind.BLADE)
	_point(tip,tint,Kind.BLADE,height*.29)
	var i := vertices.size()
	indices.append(i-3)
	indices.append(i-2)
	indices.append(i-1)


func _stalk(at: Vector3, h: float, bloom: Color, spike := false) -> void:
	var lean := random.randf_range(-.46,.23)*h
	var path := [at,at+Vector3(lean*.26,h*.59,0),at+Vector3(lean,h,0)]
	var sway := h*.26
	for i in 2:
		var w := .014*h
		for corner in 4:
			var j := i+int(corner==1 or corner==2)
			var side := 1. if corner<2 else -1.
			_point(path[j]+Vector3.RIGHT*side*w,Color("637e20").lerp(Color("d3cd53"),j*.38),Kind.BLADE,sway*j*j*.25)
		_quad()
	var r := random.randf_range(.082,.16)*h
	for corner in CORNERS:
		var offset := Vector3(corner.x,corner.y*.75,0)*r
		if spike:
			offset = Vector3(corner.x*.084+lean/h*corner.y*.19,(corner.y-1.)*.21,0)*h
		_point(path.back()+offset,bloom,Kind.SPIKE if spike else Kind.FLOWER,sway,corner)
	_quad()


func _meadow() -> void:
	# A rolling ribbon of grass hides the junction of the hill and the path.
	for i in 4750:
		var x := random.randf()*GROUND_TRAVEL
		var phase := x*TAU/GROUND_TRAVEL
		var wave := sin(phase*3.)+.58*sin(phase*8.)+.3*cos(phase*13.)
		var z := random.randf_range(-536,-444)+wave*6.
		var height := (17.+8.*wave)*random.randf_range(.29,1.39)*smoothstep(440.,530.,-z)
		var tint := Color("5e9327").lerp(Color("fff668"),random.randf()*.96+.05*wave)
		_blade(Vector3(x,0,z),height,random.randf_range(.6,1.9),tint)
	for i in 225:
		var x := random.randf()*GROUND_TRAVEL
		var size := random.randf_range(9,26)
		if sin(x*.032)>.1:
			_stalk(Vector3(x,0,random.randf_range(-518,-444)),size,Color("fff9c8"))
	for i in 320:
		var at := Vector3(random.randf()*GROUND_TRAVEL,0,random.randf_range(-451,562))
		var h := random.randf_range(2.5,8.)*(1.+.55*smoothstep(232.,445.,absf(at.z)))
		for j in 5:
			_blade(at+Vector3.RIGHT*random.randf_range(-6,6),h*random.randf_range(.4,1.),1.,Color("bcca54"))
	for site: Vector3 in [Vector3(191,28,-496),Vector3(940,14,-487),Vector3(355,13,493),
			Vector3(83,6,320),Vector3(1090,14,554),Vector3(734,4,-380)]:
		_stones(site)
	# These taller clusters sit behind actors, keeping feet and target rings clear.
	for x in [12,95,250,1074,1201,1257]:
		var edge := pow(.5+.5*cos(x*TAU/GROUND_TRAVEL),9.)
		for i in 25:
			var at := Vector3(x+random.randf_range(-44.,44.),0,random.randf_range(550.,634.))
			var height := random.randf_range(.43,1.16)*(12.+28.*edge)
			_blade(at,height,1.4,Color("b1be3a"))
			if i%5==0:
				_stalk(at,height*1.2,Color("fff7cd"))
	for i in 114:
		var x := random.randf()*GROUND_TRAVEL
		var h := random.randf_range(14.,30.)*(.87+.26*sin(x*.014726))
		_stalk(Vector3(x,0,random.randf_range(-523,-485)),h,Color("fff087"),true)


func _stones(site: Vector3, outcrop := false) -> void:
	for stone in 6:
		var r := site.y if stone==0 else site.y*random.randf_range(.12,.62)
		var x := site.x if stone==0 else site.x+random.randf_range(-2.4,2.4)*site.y
		var at := Vector3(x,0,site.z+stone*2.6)
		var h := r*random.randf_range(.44,.85)
		if outcrop:
			h *= 1.44
		for corner in CORNERS:
			var offset := Vector3((corner.x*1.52-.47)*r,.1+stone*.01,(corner.y+.3)*r)
			_point(at+offset,Color("535e28"),Kind.SHADOW,0.,corner)
		_quad()
		var apex := Vector3(.28*r,h,.13*r)
		var ring := PackedVector3Array()
		var cap := PackedVector3Array()
		for j in 8:
			var dir := Vector2.from_angle(j*TAU/8.)
			ring.append(Vector3(dir.x*r,random.randf_range(.28,.61)*h,dir.y*r*.66))
			if outcrop:
				# Tilt the broad top plane and break up the silhouette at its shoulders.
				var lip := ring[j]*.56+apex*.44
				lip.y = h*(.79+.10*dir.x*sin(site.x)+.05*cos(j*3.+x))
				cap.append(lip)
		if outcrop:
			apex.y = h*.82
		for j in 8:
			var a := ring[j]
			var b := ring[(j+1)%8]
			var light := random.randf_range(.22,.57)+a.x/r*.28
			var tint := Color("454945").lerp(Color("b9a483"),light)
			_point(at+a,tint,Kind.STONE)
			_point(at+b,tint,Kind.STONE)
			_point(at+b*Vector3(1.19,0,1.19),tint.darkened(.32),Kind.STONE)
			_point(at+a*Vector3(1.19,0,1.19),tint.darkened(.32),Kind.STONE)
			_quad()
			if outcrop:
				var shoulder := tint.lightened(.09+.12*light)
				_point(at+a,shoulder,Kind.STONE)
				_point(at+b,shoulder,Kind.STONE)
				a = cap[j]
				b = cap[(j+1)%8]
				_point(at+b,shoulder,Kind.STONE)
				_point(at+a,shoulder,Kind.STONE)
				_quad()
			_point(at+a,tint.lightened(.27),Kind.STONE)
			_point(at+b,tint.lightened(.27),Kind.STONE)
			_point(at+apex,tint.lightened(.42),Kind.STONE)
			var i := vertices.size()
			indices.append_array(PackedInt32Array([i-3,i-2,i-1]))
		for j in 12:
			var base := at+Vector3(random.randf_range(-1.5,1.5)*r,0,r*.74)
			_blade(base,random.randf_range(3.,r*.36+4.),1.,Color("a1b53e"))


func _verge() -> void:
	# The front rank stands at field y=515. Keep even the tallest flowers
	# below that line and continue the grass into the extra space on 4:3.
	for i in 5550:
		var x := random.randf()*GROUND_TRAVEL
		var z := random.randf_range(625.,1100.)
		var phase := x*TAU/GROUND_TRAVEL
		var edge := pow(.5+.5*cos(phase),6.)
		# In the taller view, alternate low green patches with taller golden grass.
		var patch := .5+.29*sin(phase*5.+z*.017)+.21*cos(phase*13.-z*.029)
		var apron := smoothstep(705.,915.,z)
		var h := random.randf_range(.36,1.35)*(23.+edge*38.+apron*(54.*patch-4.))
		z = maxf(z,495.+h*3.2+random.randf_range(0,101))
		var tint := Color("355824").lerp(Color("baca38"),random.randf())
		tint = tint.lerp(Color("327139").lerp(Color("efcd46"),patch),apron*.48)
		_blade(Vector3(x,0,z),h,random.randf_range(1.,3.4),tint)
	for x in [27,74,136,290,762,1014,1146,1195,1241]:
		_flowers(x,646.)
	for x in [83,536,912,382,1102]:
		_flowers(x,840.)
	for x in [147,204,692,995,1042,1249]:
		_flowers(x,980.)


func _flowers(x: int, depth: float) -> void:
	var edge := pow(.5+.5*cos(x*TAU/GROUND_TRAVEL),6.)
	var spike := x%2==1
	var tint := Color("99acff") if spike else Color("fffadf")
	for i in random.randi_range(6,12):
		var h := (37.+edge*27.)*random.randf_range(.55,1.11)
		var z := maxf(depth,494.+h*(3.18 if spike else 3.6))+random.randf_range(0,75.)
		_stalk(Vector3(x+random.randf_range(-25,25),0,z),h,tint,spike)


func draw_ambient(canvas: Node2D, clock: float) -> void:
	_wind(canvas,clock)
	# Hover among the flowers behind the party. Draw both sides of a wrap.
	for i in 3:
		var t := clock*(.94+.12*i)+5.7*i
		var x := fposmod(249.+382.*i+sin(t)*43.+cos(t*2.6)*9.-bank_offset,GROUND_TRAVEL)
		var y := 258.+sin(t*1.95)*12.+cos(t*3.8)*3.
		var tint := Color("ffcd57") if i==1 else Color("f8fff4")
		var flap := absf(sin(t*12.))
		for u in [x,x+GROUND_TRAVEL if x<640. else x-GROUND_TRAVEL]:
			if u < -8.-canvas.position.x or u > GROUND_TRAVEL+canvas.position.x+8.:
				continue
			var p := Vector2(u,y)
			for side in [-1,1]:
				var tip := Vector2(side*(.9+3.7*flap),-5.+1.5*flap)
				canvas.draw_line(p,p+tip,Color("6c593e"),3.,true)
				canvas.draw_line(p,p+tip*.88,tint,2.5,true)


# Use the battle clock rather than a particle simulation so pausing and
# scrubbing the arena viewer preserve the whole gust, including its tail.
func _wind(canvas: Node2D, clock: float) -> void:
	var width := GROUND_TRAVEL+2.*canvas.position.x
	for i in 3:
		var cycle: float = clock/(7.3+i*.51)+[.14,.84,.39][i]
		var phase := floorf(cycle)*2.4+i*4.1
		var head := (cycle-floorf(cycle))*1.55*(width+580.)-canvas.position.x-155.
		if head > width-canvas.position.x+425.:
			continue
		var y := 200.+i*155.+sin(phase)*36.
		var scale := .8+.17*i
		for j in 2:
			var line := PackedVector2Array()
			var colors := PackedColorArray()
			for k in 41:
				var t := k/40.
				var x := head-(1.-t)*(245.-j*95.)*scale-j*60.
				var p := _wind_path(x,y,phase)
				p.y += j*(8.+5.*sin(t*5.+phase))
				line.append(p)
				colors.append(Color(1.,1.,.88,(.55-j*.23)*sin(PI*t)))
			canvas.draw_polyline_colors(line,colors,1.6*scale,true)
		for j in 6:
			var seed := phase+float(j)*2.37
			var x := head+48.-j*56.+sin(seed*5.)*25.+sin(clock*2.+seed)*24.
			var p := _wind_path(x,y,phase)
			p.y += sin(seed*3.1)*19.+sin(clock*4.+seed)*10.
			var spin := clock*(5.+sin(seed))+seed
			var along := Vector2.from_angle(.95*sin(spin*.7)+.18)*scale*(6.6+1.8*cos(seed))
			var across := along.orthogonal()*(.15+.33*absf(cos(spin)))
			var tint := Color("88bd36").lerp(Color("f5bd3c"),.5+.5*sin(seed))
			var base := p-along*.26
			var tip := p+along+across*.4
			canvas.draw_colored_polygon([p-along,base-across,p+along*.45-across*.64,tip],tint.darkened(.36))
			canvas.draw_colored_polygon([p-along,base+across,tip],tint.lightened(.19))


func _wind_path(x: float, y: float, phase: float) -> Vector2:
	var wave := x*.013+phase
	return Vector2(x,y+sin(wave)*19.+sin(wave*2.1)*6.+sin(x*.005-phase)*24.)
