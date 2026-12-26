extends "res://combat/view/arena_scenery.gd"

var rng := RandomNumberGenerator.new()
var mesh_builder := SurfaceTool.new()


func build() -> void:
	rng.seed = 912
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://combat/view/cinder_props.gdshader")
	surfaces.append(stone)
	for depth in 3:
		var span := Layer.new()
		span.travel_per_fight = [290.,GROUND_TRAVEL,1540.][depth]
		span.foreground = depth == 2
		add_child(span)
		mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		match depth:
			0:
				_tower(187,-660,116)
				_tower(1062,-660,81)
				for i in 58:
					_spire(i*22.,-715,28,rng.randf_range(3,29))
			1:
				for x in [58,347,914,1220]:
					_tree(Vector3(x,0,-532),rng.randf_range(67,114),1 if x<640 else -1)
				for i in 87:
					var x := i*14.8
					_spire(x,-546,18,rng.randf_range(2,10)+24*pow(absf(cos(x*.013)),10))
			2:
				for i in 70:
					_spire(i*18.3,663,32,rng.randf_range(16,56)+40*pow(absf(cos(i*.18)),8))
		var rocks := MeshInstance3D.new()
		rocks.mesh = mesh_builder.commit()
		rocks.material_override = stone
		span.add_child(rocks)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	mesh_builder.set_uv(Vector2.ZERO)
	mesh_builder.set_color(tint.srgb_to_linear())
	for point in [a,b,c,a,c,d]:
		mesh_builder.add_vertex(point)


func _spire(x: float, z: float, r: float, h: float) -> void:
	var base := Vector3(x,-350 if z>0 else -24,z)
	var top := Vector3(x+rng.randf_range(-8,8),h,z)
	var tint := Color("311e2a") if z < 0 else Color("160f1c")
	for i in 6:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6)*r
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/6)*r
		_quad(base+a,base+b,top+b*.71,top+a*.71,tint*rng.randf_range(.57,1.23))
		_quad(top+a*.71,top+b*.71,top,top,tint.lerp(Color("e35827"),rng.randf_range(.07,.39)))


func _tower(x: float, z: float, height: float) -> void:
	var foot := Vector3(x,-25,z)
	var top := Vector3(x,height,z)
	var side := Vector3.RIGHT*24
	_quad(foot-side*1.4,foot+side*1.4,top+side,top-side,Color("44212b"))
	_quad(foot-side*1.4,foot-side*.48,top-side*.34,top-side,Color("632d31"))
	for y in [-5,-31]:
		var ledge := top+Vector3(0,y,3)
		var lip := side*1.19
		_quad(ledge-lip,ledge+lip,ledge+lip+Vector3.UP*4,ledge-lip+Vector3.UP*4,Color("301626"))
	var pole := top+Vector3(-16,34,0)
	_quad(pole,pole+Vector3.RIGHT*2,top-Vector3.RIGHT*14,top-Vector3.RIGHT*16,Color("301626"))
	_banner(pole)
	for i in 5:
		var a := top+Vector3(i*12-28,-2,0)
		var rise := Vector3.UP*rng.randf_range(4,17)
		_quad(a,a+Vector3.RIGHT*8,a+Vector3.RIGHT*8+rise,a+rise,Color("44212b"))
	for i in 3:
		var a := top+Vector3(i*14-16,-24,2)
		_quad(a,a+Vector3.RIGHT*4,a+Vector3(4,13,0),a+Vector3.UP*13,Color("ff923b"))


func _banner(pole: Vector3) -> void:
	# The pennant tapers into two ragged tails. UV.x pins the cloth to its pole.
	mesh_builder.set_color(Color("b52429").srgb_to_linear())
	for row in 2:
		for i in 12:
			for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var u: float = (i+corner.x)/12.
				var v: float = (row+corner.y)*.5
				var length := 48.-14.*sin(v*PI)-5.*v
				mesh_builder.set_uv(Vector2(u,pole.x))
				mesh_builder.add_vertex(pole+Vector3(u*length,-v*(15.-5.*u),1))


func _tree(base: Vector3, height: float, direction: int) -> void:
	var a := base
	for i in 5:
		var b := a+Vector3(direction*rng.randf_range(-8,14),height*.2,0)
		var w := Vector3.RIGHT*(6-i)
		_quad(a-w,a+w,b+w*.81,b-w*.81,Color("251422"))
		if i>0:
			var tip := b+Vector3((1 if i%2 else -1)*height*.23,height*.12,0)
			_quad(b-Vector3.UP*4,b,tip,tip-Vector3.UP*2,Color("251422"))
			_quad(tip,tip-Vector3.RIGHT*3,tip+Vector3(3,14,0),tip,Color("251422"))
		a = b


# Integrate the gust speed so accelerating the wind never jumps a particle.
func _wind(clock: float) -> float:
	return clock-.52*cos(clock*1.1)-.075*cos(clock*2.6)


func draw_ambient(canvas: Node2D, clock: float) -> void:
	var wind := _wind(clock)
	_ash(canvas,clock,wind,140,67.,76.,235.,.7)
	_ash(canvas,clock,wind,76,119.,187.,302.,1.2)
	for i in 78:
		var t := fposmod(clock*(.14+.023*(i%5))+i*.618,1.)
		var x := fposmod(i*139.7-horizon_offset+wind*53+sin(t*9+i)*13,1280)
		var point := Vector2(x,291-t*(122+i%7*15)).round()
		var tint := Color(1,.55+.37*t,.17,sin(t*PI))
		canvas.draw_line(point,point+Vector2(-3,2),tint,1.6)
		if i%3 == 0:
			canvas.glow(point,7,tint,.35*tint.a)


func draw_foreground(canvas: Node2D, clock: float) -> void:
	_ash(canvas,clock,_wind(clock),42,193.,495.,148.,1.9)


func _ash(canvas: Node2D, clock: float, wind: float, count: int, speed: float, top: float, height: float, size: float) -> void:
	var width := 1280.+2.*canvas.position.x
	var travel := horizon_offset*speed/67.
	for i in count:
		var seed := i*71.37+speed
		var phase := clock*(1.4+.17*(i%7))+seed
		var age := fposmod(seed*.618+clock*(.082+.006*(i%9)),1.)
		var x := seed*11.7+wind*speed*(.8+.06*(i%8))-travel+9.*sin(phase)
		var y := top+height*age+14.*sin(phase*.7)+9.*sin(x*.021-clock*3.)
		var point := Vector2(fposmod(x,width+24.)-canvas.position.x-12.,y)
		var turn := sin(phase*2.)
		var alpha := sin(PI*age)*(.34+.4*absf(turn))
		var tint := Color("3d2531") if y<235 and i%3 else Color("edd2b5")
		tint.a = alpha*(.57 if y>300 else .9)
		var tip := Vector2(1.5+turn,cos(phase)*.85)*size
		canvas.draw_line(point-tip,point,tint,size,true)
