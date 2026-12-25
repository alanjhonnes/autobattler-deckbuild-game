extends RefCounted

## Build each repeating span once. Facet colors bake in the cold sky light,
## keeping the small silhouettes crisp even without runtime shadow maps.
var mesh := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var group: Node3D
var material := ShaderMaterial.new()
var placement := Transform3D.IDENTITY
const INK := Color("111a2c")
const SLATE := Color("364960")
const BRASS := Color("bd8150")


func _begin(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	group = Node3D.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_uv(Vector2.ZERO)


func _finish() -> Node3D:
	material.shader = preload("res://combat/view/waystation_stone.gdshader")
	var span := mesh.commit()
	for x in [-1280,0,1280,2560]:
		var instance := MeshInstance3D.new()
		instance.mesh = span
		instance.material_override = material
		instance.position.x = x
		group.add_child(instance)
	return group


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, wind := 0.0) -> void:
	mesh.set_normal((b-a).cross(c-a).normalized())
	mesh.set_color(color.srgb_to_linear())
	for point in [a,b,c,a,c,d]:
		if wind:
			mesh.set_uv(Vector2(wind if point == c or point == d else 0.0,a.x))
		mesh.add_vertex(placement * point)
	if wind:
		mesh.set_uv(Vector2.ZERO)


func _block(base: Vector3, w: float, h: float, depth: float, color: Color, lean := 0.0) -> void:
	var a := base + Vector3(-w/2,0,depth/2)
	var b := a + Vector3.RIGHT*w
	var c := b + Vector3.FORWARD*depth
	var d := a + Vector3.FORWARD*depth
	var up := Vector3(lean,h,0)
	_face(a,b,b+up,a+up,color)
	_face(a+up,b+up,c+up,d+up,color.lerp(Color("93b5ce"),.19))
	if lean != 0:
		_face(a,d,d+up,a+up,color.darkened(.24))
		_face(b,c,c+up,b+up,color.darkened(.24))


func _pine(root: Vector3, h: float, color: Color, dense := false) -> void:
	_block(root,h*.027,h*.85,4,color.darkened(.12))
	var layers := 10 if dense else 6
	for i in layers:
		var f := float(i)/layers
		var tip := root + Vector3.UP*h*(1.0-.78*f)
		var base := tip-Vector3.UP*h*(.14+.12*f)
		var radius := h*(.043+f*.15)
		var branches := 12 if dense else 6
		for j in branches:
			var angle := j*TAU/branches+rng.randf_range(-.16,.16)
			var spread := PI/branches*1.42
			var left := Vector3(cos(angle-spread),0,sin(angle-spread))
			var right := Vector3(cos(angle+spread),0,sin(angle+spread))
			var end := base+Vector3(cos(angle),rng.randf_range(-.28,.08),sin(angle))*radius*rng.randf_range(.82,1.27)
			var a := base + left*radius*.72 + Vector3.UP*radius*.27
			var b := base + right*radius*.72 + Vector3.UP*radius*.27
			var needle := color.lerp(Color("48768b"),rng.randf_range(.015,.16))
			_face(a,end,tip,tip,needle)
			_face(end,b,tip,tip,needle.darkened(.14))
			if dense and j%2 == 0:
				_face(a,a.lerp(end,.68),a.lerp(end,.53)+Vector3.DOWN*radius*.21,a,needle)


func _crag(p: Vector3, w: float, h: float, depth: float, color: Color) -> void:
	# Tilted, chipped stones with a separate crown and split front faces.
	var top := p+Vector3(w*rng.randf_range(-.23,.23),h,0)
	var a := p+Vector3(w,0,0)
	var b := top+Vector3(w*.5,-h*.23,0)
	for i in range(1,8):
		var angle := i*TAU/7
		var axis := Vector3(cos(angle)*w,0,sin(angle)*depth)
		var c := p + axis*rng.randf_range(.82,1.16)
		var d := top + axis*rng.randf_range(.41,.79) - Vector3.UP*h*rng.randf_range(.02,.41)
		var shade := rng.randf_range(.04,.29)
		_face(a,c,d,b,color.darkened(shade))
		_face(b,d,top,top,color.lerp(Color("7391b3"),.12*shade+.052))
		a = c
		b = d


func _spire(p: Vector3, width: float, height: float) -> void:
	var stone := Color("253954")
	_block(p,width,height,26,stone)
	var ledge := p+Vector3.UP*height
	_block(ledge,width+5,4,31,SLATE)
	_block(ledge+Vector3.UP*4,width+9,4,34,INK)
	var peak := ledge + Vector3.UP*width*1.68
	for i in 8:
		var a := Vector3(cos(i*TAU/8),.27,sin(i*TAU/8))
		var b := Vector3(cos((i+1)*TAU/8),.27,sin((i+1)*TAU/8))
		_face(ledge+a*width*.72,ledge+b*width*.72,peak,peak,INK.lerp(SLATE,i*.12))
	_block(peak,2,9,3,BRASS)
	for dx in [-1,1]:
		var slot := ledge + Vector3(dx*width*.19,-17,14)
		_block(slot,4,12,2,INK)
		_block(slot,2,8,3,Color("ffc580"))


func _tower(p: Vector3) -> void:
	var stone := Color("213552")
	_block(p,78,112,40,stone)
	# The upper storey has partly collapsed on the bridge side.
	for i in 7:
		var height := [23,14,15,4,0,4,6][i] as int
		_block(p+Vector3(i*11-33,111,0),11,height+1,42,stone)
	for i in 10:
		for j in 4:
			if rng.randf() < .48:
				var xy := Vector3(-31+j*18+(i%2)*6,i*11,21)
				_block(p+xy,rng.randf_range(10,18),9,2,stone.lightened(rng.randf_range(.02,.08)))
	for dx in [-1,1]:
		_block(p+Vector3(dx*35,0,21),7,115,8,SLATE.darkened(.18))
	for floor_id in 3:
		var ledge := p+Vector3(0,12+floor_id*35,26)
		_block(ledge,83,5,7,INK)
		_block(ledge+Vector3.UP*4,86,2,9,SLATE)
		for j in [-1,0,1]:
			var opening := ledge+Vector3(j*18,7,0)
			_block(opening,9,18,6,INK)
			for sign_x in [-1,1]:
				_block(opening+Vector3(sign_x*2.3,18,0),4.6,6,5,INK,-sign_x*2.3)
			if rng.randf() > .42:
				_block(opening+Vector3(0,1,4),4,13,3,Color("ee9c51"))
				_block(opening+Vector3(0,1,6),2,7,1,Color("fff4ad"))
	_spire(p+Vector3(-51,0,9),28,91)
	_spire(p+Vector3(52,0,11),21,66)
	var flag := p+Vector3(-14,109,8)
	_block(flag,2,37,2,INK)
	_face(flag+Vector3.UP*34,flag+Vector3.UP*23,flag+Vector3(-31,18,0),flag+Vector3(-22,31,0),Color("933c51"),3.0)


func _arch(p: Vector3, index: int) -> void:
	var stone := Color("273d57")
	_block(p,23,50,32,stone)
	_block(p+Vector3(49,48,0),99,9,35,stone)
	_block(p+Vector3.UP*37,30,5,36,SLATE)
	_block(p+Vector3.UP*1,29,10,42,stone.darkened(.25))
	_block(p+Vector3.UP*57,102,2,34,Color("587c91"))
	for i in 8:
		if (index*7+i)%15 > 2:
			_block(p+Vector3(i*12,59,14),11,rng.randf_range(2,6),4,stone)
		var v := p+Vector3(rng.randf_range(-5,7),rng.randf_range(12,34),17)
		_block(v,7,3,2,SLATE)
	for sign_x in [-1,1]:
		for j in 8:
			var a := float(j)*PI/16
			var b := float(j+1)*PI/16
			var v := p + Vector3(49,14,17)
			var left := Vector3(sign_x*cos(a),sin(a),0)
			var right := Vector3(sign_x*cos(b),sin(b),0)
			var l := v+left*34
			var r := v+right*34
			_face(l,r,Vector3(r.x,v.y+34,r.z),Vector3(l.x,v.y+34,l.z),stone)
			v.z += 2
			_face(v+left*34,v+right*34,v+right*39,v+left*39,SLATE.lightened(rng.randf()*.085))
	if index%2 == 0:
		_block(p+Vector3(0,59,0),4,14,4,INK)
		_block(p+Vector3(0,72,0),5,6,5,Color("ffc578"))
		_block(p+Vector3(0,78,0),9,2,7,INK)


func build_shore() -> Node3D:
	_begin(521)
	for i in 21:
		_crag(Vector3(rng.randf_range(294,521),-11,-629),36,rng.randf_range(17,45),30,Color("263b50"))
	# The orthographic camera gives distant masonry no perspective shrinkage.
	var base := Vector3(392,-10,-653)
	placement = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.72),base)
	_tower(Vector3.ZERO)
	placement = Transform3D.IDENTITY
	_spire(Vector3(293,-10,-668),21,69)
	for i in 8:
		# Even the front lip of each pier sits beyond the water's far edge.
		_arch(Vector3(488+i*98,-17,-616),i)
	return _finish()


func build_pines() -> Node3D:
	_begin(522)
	for edge in [0,1280]:
		for i in 32:
			var x := rng.randf_range(0,305)
			var h := rng.randf_range(34,100)*(1.-x/520.)
			_pine(Vector3(absf(edge-x),-3,-550),h,Color("2b445b"))
		for i in 22:
			var x := rng.randf_range(0,260)
			var p := Vector3(absf(edge-x),-4,-536+rng.randf_range(-14,14))
			_pine(p,rng.randf_range(90,174)-x*.30,Color("13263c"),true)
		for i in 25:
			var x := rng.randf_range(0,264)
			var p := Vector3(absf(edge-x),-16,rng.randf_range(-539,-516))
			_crag(p,rng.randf_range(29,51),rng.randf_range(31,65),39,Color("192b3e"))
	return _finish()


func _lantern(root: Vector3) -> void:
	const METAL := Color("352538")
	const TRIM := Color("a36036")
	_block(root,20,114,20,INK)
	_block(root+Vector3(0,45,11),14,57,3,METAL)
	for dx in [-8,8]:
		_block(root+Vector3(dx,48,14),2,46,2,TRIM)
	_block(root+Vector3.UP*44,36,8,36,SLATE)
	_block(root+Vector3.UP*51,31,5,32,INK)
	for y in [63,89,96]:
		_block(root+Vector3.UP*y,26,3,25,TRIM)
	_block(root+Vector3.UP*99,37,7,35,METAL)
	_block(root+Vector3.UP*104,47,5,44,INK)
	_block(root+Vector3.UP*109,32,42,32,Color("ff9132"))
	_block(root+Vector3(0,113,17),20,34,2,Color("fff0a0"))
	for dx in [-16,16]:
		_block(root+Vector3(dx,108,18),5,43,5,INK)
		_block(root+Vector3(dx,114,21),2,31,2,TRIM)
	for y in [114,145]:
		_block(root+Vector3(0,y,20),32,3,3,METAL)
	for sign_x in [-1,1]:
		for sign_y in [-1,1]:
			var corner := root+Vector3(0,130,24)
			var a: Vector3 = corner + Vector3.RIGHT*sign_x*11
			var b: Vector3 = corner + Vector3.UP*sign_y*15
			_face(a,b,b+Vector3.RIGHT*2,a+Vector3.RIGHT*2,METAL)
	_block(root+Vector3.UP*150,53,4,48,TRIM)
	_block(root+Vector3.UP*154,53,5,48,INK)
	for i in 5:
		_block(root+Vector3.UP*(159+i*4),43-i*8,5,43-i*8,METAL.lightened(i*.024))
	_block(root+Vector3.UP*178,5,12,5,BRASS)
	_block(root+Vector3.UP*183,11,4,9,TRIM)


func _rushes(root: Vector3, h: float) -> void:
	for j in 18:
		var base := root + Vector3(rng.randf_range(-16,16),0,rng.randf_range(-8,8))
		var tip := base + Vector3(rng.randf_range(-.92,.92),rng.randf_range(.36,1.1),0)*h
		var mid := base.lerp(tip,.54) + Vector3.UP*h*.26
		var color := INK.lerp(Color("395859"),rng.randf()*.8)
		var width := Vector3.RIGHT*rng.randf_range(1.4,3.5)
		_face(base,mid+width,tip,mid-width,color,2.2)
		if j%7 == 0:
			_block(tip,4,12,4,Color("865037"),(tip.x-base.x)*.093)


func _pennant(p: Vector3, h: float) -> void:
	var w := h*.29
	for side in [-1,1]:
		var a: Vector3 = p+Vector3.RIGHT*side*w
		var b: Vector3 = p+Vector3.RIGHT*side
		_face(a,b,b-Vector3.UP*h*.54,a-Vector3.UP*h,Color("662840"),3.8)
		_face(a,a+Vector3.RIGHT*2,a+Vector3.RIGHT*2-Vector3.UP*h,a-Vector3.UP*h,BRASS,3.8)
	_block(p-Vector3.UP*4,w*2+6,5,4,INK)
	_block(p-Vector3.UP*2,w*2+3,2,5,BRASS)


func _rope(start: Vector3, width: float, sag: float) -> void:
	var a := start
	for i in range(1,41):
		var t := i/40.0
		var b := start + Vector3(width*t,-4*sag*t*(1-t),0)
		_face(a,b,b+Vector3.UP*5,a+Vector3.UP*5,INK)
		var lift := Vector3(0,4,1)
		_face(a+lift,b+lift,b+lift+Vector3.UP,a+lift+Vector3.UP,Color("745444"))
		if i%5 == 0:
			_block(b-Vector3.UP,3,7,4,Color("433442"),-2)
		if i in [9,15,21,27] and start.z < 0:
			_pennant(b,rng.randf_range(18,35))
		a = b


func build_quay() -> Node3D:
	_begin(323)
	for i in 59:
		var p := Vector3(rng.randf_range(0,1280),0,-285+rng.randf_range(-8,8))
		_crag(p,rng.randf_range(14,41),rng.randf_range(7,24),19,Color("2d4153"))
		if i%3 == 0:
			_rushes(p,34)
	for x in [218,430]:
		_lantern(Vector3(x,-49,-227))
		for i in 6:
			_crag(Vector3(x+rng.randf_range(-40,40),0,-207),14,rng.randf_range(5,12),12,INK)
	var edge := Vector3(0,0,-251)
	for i in 7:
		_block(edge+Vector3.UP*i*43,84,41,80,INK.lightened(rng.randf()*.07))
	_block(edge+Vector3.UP*198,109,13,96,SLATE)
	_block(edge+Vector3.UP*216,96,7,93,INK)
	for side in [-1,1]:
		var corner := edge+Vector3(side*33,0,43)
		_block(corner,9,194,9,INK)
		_block(corner,3,195,11,Color("725041"))
		for i in 5:
			_block(corner+Vector3.UP*(i*43),17,4,12,SLATE)
		_crag(corner,37,45,26,INK)
		_rushes(corner,69)
	_rope(Vector3(0,265,-201),340,38)
	_rope(Vector3(942,272,-201),338,59)
	return _finish()


func build_foreground() -> Node3D:
	# Continue the quay's sequence so splitting the mesh preserves placement.
	_begin()
	for x in [22,1258]:
		var p := Vector3(x,0,301)
		_block(p,46,99,46,INK)
		for i in 3:
			_block(p+Vector3.UP*(68+i*6),52,5,51,Color("654839"))
		for i in 17:
			var dx := rng.randf_range(4,260)
			var root := Vector3(dx if x<640 else 1280-dx,0,rng.randf_range(289,340))
			_crag(root,rng.randf_range(22,63),rng.randf_range(22,59)*(1.1-dx*.0024),39,INK.lightened(.055*rng.randf()))
			if i%4 == 0:
				_rushes(root,85 if dx<65 else 41)
		var cleat := Vector3(257 if x<640 else 1023,0,306)
		_block(cleat,16,39,23,INK)
		_block(cleat+Vector3.UP*31,26,8,28,Color("34354b"))
		for i in 3:
			_block(cleat+Vector3.UP*(12+i*6),19,5,26,Color("624936"))
	_rope(Vector3(22,74,330),255,78)
	_rope(Vector3(1003,74,330),255,78)
	return _finish()
