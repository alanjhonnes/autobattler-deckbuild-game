extends "res://combat/view/arena_scenery.gd"


func build() -> void:
	var masonry := Sanctuary.new()
	var shrine := masonry.shrine()
	shrine.position.z = -95.
	layer(shrine,48.)
	bank = masonry.colonnade()
	bank.position.z = -155.
	# The colonnade stands across the water, just in front of the shrine.
	layer(bank,96.)
	var near := masonry.garden()
	mark_foreground(near)
	layer(near,1560.)
	surfaces.append(masonry.material)


class Sanctuary extends "res://combat/view/waystation_scenery.gd":
	const MARBLE := Color("b2bea0")
	const JADE := Color("21575a")
	const GOLD := Color("f4bd56")

	func _vine(p: Vector3, length: int) -> void:
		for i in length:
			var side := 1 if i%2 else -1
			var tip := p+Vector3(side*rng.randf_range(5,12),-10,1)
			var tint := Color("509447").lerp(Color("113e36"),rng.randf())
			_face(p,p+Vector3.DOWN*7,tip,tip,tint,1.2)
			p += Vector3(rng.randf_range(-2,2),-5,0)

	func _column(p: Vector3, h: float, w: float) -> void:
		_block(p,w*1.55,9,w*1.45,JADE)
		_block(p+Vector3.UP*9,w*1.34,5,w*1.32,MARBLE)
		for j in 5:
			var tint := MARBLE.darkened([.45,.27,.09,.21,.38][j])
			_block(p+Vector3((j-2)*w*.2,14,0),w*.2,h-14,w*.92,tint)
		var top := p+Vector3.UP*h
		_block(top-Vector3.UP*9,w*1.13,5,w,JADE)
		_block(top-Vector3.UP*5,w*1.2,3,w*1.1,GOLD)
		_block(top,w*1.46,8,w*1.38,MARBLE)
		for j in 6:
			var a := top+Vector3(rng.randf_range(-.62,.62)*w,9,w*.73)
			_crag(a,8,rng.randf_range(3,9),5,Color("477744"))
			_vine(a,rng.randi_range(1,11))

	func _halo(center: Vector3, radius: float, width: float, tint: Color) -> void:
		for i in 64:
			var a := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/64)
			var b := Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*TAU/64)
			_face(center+a*radius,center+b*radius,center+b*(radius+width),
				center+a*(radius+width),tint.darkened(.19 if i%8==0 else 0.))

	func shrine() -> Node3D:
		_begin(737)
		# Keep the crest below the HUD when the nine-unit roster reduces the viewport.
		placement = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.78),Vector3(640,60,-760))
		var center := Vector3.ZERO
		_halo(center,51,12,JADE)
		_halo(center+Vector3.BACK,52,2,GOLD)
		_halo(center,42,2,Color("fff296"))
		for i in 8:
			var axis := Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/8)
			var side := axis.cross(Vector3.BACK)*5
			var p := center+axis*58+Vector3.BACK*2
			_face(p+side,p+axis*15,p-side,p-axis*11,GOLD)
		_face(center+Vector3.UP*29,center+Vector3.RIGHT*13,center+Vector3.DOWN*29,
			center+Vector3.LEFT*13,Color("fff2ac"))
		_face(center+Vector3(0,22,1),center+Vector3(9,0,1),center+Vector3(0,-22,1),
			center+Vector3(-9,0,1),Color("33dbcb"))
		placement = Transform3D.IDENTITY
		for i in 4:
			_block(Vector3(640,i*6,-740),213-i*31,6,41-i*6,JADE.lerp(MARBLE,i*.24))
		for x in [35,232,486,794,1048,1245]:
			_column(Vector3(x,0,-755),rng.randf_range(62,112),25)
		return _finish()

	func colonnade() -> Node3D:
		_begin()
		for side: int in [1,-1]:
			var x := 640-side*555
			_column(Vector3(x,0,-580),182,49)
			_column(Vector3(x+side*141,0,-580),rng.randf_range(62,103),39)
			_block(Vector3(x-side*42,189,-580),183,19,54,JADE)
			_block(Vector3(x-side*42,191,-580),183,3,56,GOLD)
			for j in 14:
				_vine(Vector3(x+rng.randf_range(-92,47),190,-549),rng.randi_range(2,18))
		for i in 55:
			var x := rng.randf_range(0,1280)
			if absf(x-640)>307:
				_crag(Vector3(x,-4,-517),rng.randf_range(12,50),rng.randf_range(10,38),28,JADE)
		return _finish()

	func garden() -> Node3D:
		_begin()
		for i in 90:
			var x := rng.randf_range(0,1280)
			var p := Vector3(x,0,695)
			var h := rng.randf_range(10,21)+9*pow(absf(x-640)/640.,4)
			_crag(p,29,h,22,Color("143639"))
			for j in 5:
				var tip := p+Vector3(rng.randf_range(-43,43),h*rng.randf_range(.9,1.43),25)
				var mid := p.lerp(tip,.65)
				_face(p,mid+Vector3.LEFT*9,tip,mid+Vector3.RIGHT*9,Color("228267").darkened(rng.randf_range(.1,.69)),1.5)
		return _finish()
