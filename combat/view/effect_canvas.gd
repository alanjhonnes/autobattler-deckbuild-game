extends Node2D

## Both field layers use the same logical coordinates as projected feet.
## Their horizontal offset is the extra scenery visible on each side.
const ICE := Color("adeaff")
const GOLD := Color("ffdc7d")
const VENOM := Color("aeed68")
const INK := Color("100e24")
const PEARL := Color("fffbea")

var halo := GradientTexture2D.new()
var artwork := Transform2D.IDENTITY


func scale_artwork(point: Vector2, factor: float) -> void:
	# Keep the contact point fixed, including when rings add a local squash.
	artwork = Transform2D(0,Vector2.ONE*factor,0,point*(1.0-factor))
	draw_set_transform_matrix(artwork)


func _ready() -> void:
	halo.width = 192
	halo.height = 192
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.5,.5)
	halo.fill_to = Vector2(1,.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0,.14,.36,.72,1])
	halo.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.74),Color(1,1,1,.32),Color(1,1,1,.058),Color(1,1,1,0)])


func glow(p: Vector2, radius: float, color: Color, alpha: float, height := 1.0) -> void:
	var extent := Vector2(radius,radius*height)
	draw_texture_rect(halo, Rect2(p-extent,2*extent),false,Color(color,alpha))


func star(p: Vector2, length: float, color: Color, aspect := 1.0) -> void:
	if length < .2 or color.a < .01:
		return
	var points := PackedVector2Array()
	for i in 8:
		var ray := Vector2.from_angle(i*PI/4)
		ray.y *= aspect
		points.append(p+ray*(length if i%2 == 0 else length*.26))
	draw_colored_polygon(points,color)


func _slash(p: Vector2, angle: float, length: float, bend: float, width: float, tint: Color, alpha: float) -> void:
	if width < .1 or alpha < .01:
		return
	# Build both edges of a tapered, curved stroke. The hot edge is narrower.
	var axis := Vector2.from_angle(angle)
	var normal := axis.orthogonal()
	for layer in 2:
		var path := PackedVector2Array()
		for i in 24:
			var u := (i if i < 13 else 24-i)/6.0 - 1.0
			var offset := width * (1.0 if layer == 0 else .34) * (1 if i < 13 else -1)
			var h := (bend+offset) * (1.0-u*u)
			path.append(p+axis*length*u+normal*(h-bend))
		draw_colored_polygon(path,Color(tint if layer == 0 else PEARL,alpha*(.78 if layer == 0 else 1.0)))


func _ring(p: Vector2, radius: float, color: Color, width: float, squash := .25) -> void:
	draw_set_transform_matrix(artwork * Transform2D(0,Vector2(1,squash),0,p))
	draw_arc(Vector2.ZERO,radius,0,TAU,64,color,width,true)
	draw_set_transform_matrix(artwork)


func _sigil(p: Vector2, r: float, tint: Color, alpha: float, rotation_angle: float, squash := .25) -> void:
	glow(p,r*1.65,tint,.36*alpha,squash)
	_ring(p,r,Color(tint,.8*alpha),2.3,squash)
	_ring(p,r-7,Color(tint,.54*alpha),1.2,squash)
	var shape := Vector2(1,squash)
	for i in 12:
		var axis := Vector2.from_angle(rotation_angle+i*TAU/12)
		var s := p+axis*r*shape
		var normal := axis.orthogonal()*shape
		if i%3 == 0:
			var a := axis*9*shape
			draw_colored_polygon([s-a,s+normal*4,s+a,s-normal*4],Color(tint,alpha))
			draw_circle(s,1.8,Color(PEARL,alpha))
		else:
			draw_line(s-axis*10*shape,s-axis*4*shape,Color(tint,alpha),2,true)


func _firefly(i: int, clock: float, travel: float, tint: Color) -> void:
	# Near insects drift faster across the frame. Two beats give each
	# one a long glide, a short hover and a pulse of light of its own.
	var depth := fposmod(i*.38197,1.)
	var phase := clock*(.71+.079*(i%6))+i*2.47
	var drift := Vector2(sin(phase)*27+sin(phase*2.1)*7,cos(phase*.83)*14+sin(phase*2.32)*6)
	var x := fposmod(149.37*i+drift.x-travel*(.18+depth*.68),1280)
	var y := 136+depth*157+sin(i*18.17)*44+drift.y
	var p := Vector2(x,y)
	var beat := .5+.5*sin(phase*2.08+sin(i+clock*.67))
	var strength := (.12+.88*beat*beat)*(.61+.39*depth)
	var r := (.61+depth*1.03)*(.64+.77*beat)
	var glint := maxf(0.,beat-.87)*4. if depth>.47 else 0.
	_firefly_glow(p,r,tint,strength,glint)
	if minf(x,1280-x)<17*r+position.x:
		_firefly_glow(p+Vector2(1280 if x<640 else -1280,0),r,tint,strength,glint)


func _firefly_glow(p: Vector2, r: float, tint: Color, strength: float, glint: float) -> void:
	# Keep the core, aura and glints on the same texture so nearby
	# particles batch together even as their brightness changes.
	glow(p,17*r,Color("ffae32"),strength*.47)
	glow(p,6*r,tint,strength*.87)
	glow(p,2.56*r,PEARL,minf(1.,strength*1.94))
	glow(p,1.6*r,PEARL,strength)
	if glint>0:
		glow(p,4*r,PEARL,glint,.18)
		glow(p,.79*r,PEARL,glint,3.6)


func motes(clock: float, travel: float, level, bank_offset: float) -> void:
	for i in level.pollen:
		var t := fposmod(i*.38197+clock*(.052+.009*(i%5)),1)
		var x := fposmod(i*239.61+sin(clock*.7+i)*18+86*t-travel,1280)
		var p := Vector2(x,76+283*t)
		glow(p,1.7,Color("fff2bb"),.83*sin(PI*t),1.58)
		if minf(x,1280-x)<position.x:
			glow(p+Vector2(1280 if x<640 else -1280,0),1.7,Color("fff2bb"),.83*sin(PI*t),1.58)
	for i: int in level.fireflies:
		if level.firefly_tint.a > 0:
			_firefly(i,clock,travel,level.firefly_tint)
			continue
		var phase := clock*(.27+.09*(i%5))+i*1.931
		var p := Vector2(fposmod(147.63*i+sin(phase)*18-travel*.36,1280),239+sin(i*18.17)*76+cos(phase)*17)
		var brightness := pow(.5+.5*sin(phase*2.4),2.0)
		var tint := Color("ffd785") if i%3 == 0 else ICE
		glow(p,13,tint,brightness*.56)
		draw_rect(Rect2(p.round(),Vector2(2,2)),Color(tint,brightness))
	for lamp: float in level.ember_sources:
		for i in 6:
			var t := fposmod(clock*.47+i*.172+lamp*.003,1)
			var p := Vector2(fposmod(lamp-bank_offset+sin(i*5.6+clock*2)*19+19*t,1280),206-t*81)
			draw_rect(Rect2(p.round(),Vector2(2,3)),Color(GOLD,sin(t*PI)*.85))


func footing(p: Vector2, unit: CombatantState, clock: float, focused: bool, grid := false) -> void:
	if not unit.in_category(StatusDefinition.Category.BUFF).is_empty():
		var buffs := unit.in_category(StatusDefinition.Category.BUFF)
		buffs.sort_custom(func(a: StatusInstance, b: StatusInstance): return a.definition.priority < b.definition.priority)
		var tint: Color = buffs[0].definition.tint
		_ring(p,60,Color(tint,.72),2.4)
		for i in 3:
			var phase := clock*1.75+TAU*i/3
			var gem := p+Vector2(cos(phase)*60,sin(phase)*15)
			glow(gem,18,tint,.7)
			star(gem,4,PEARL,1.5)
	if focused:
		_ring(p,42 if grid else 67,Color("76fcd9"),2.5)
	if unit.in_category(StatusDefinition.Category.AILMENT):
		for i in 4:
			var f := fposmod(clock*.9+i*.267,1)
			var b := p+Vector2((46+8*sin(clock*4+i))*(1 if i<2 else -1),-f*63)
			draw_circle(b,2.5+i*.45,Color(unit.in_category(StatusDefinition.Category.AILMENT)[0].definition.tint,.72*sin(f*PI)),false,1.4,true)


func charge_ground(c, clock: float) -> void:
	var tint: Color = c.style.tint
	var alpha: float = c.strength
	if c.warning:
		var source := Color("b070ff") if c.style.motif == &"eclipse" else tint
		_sigil(c.foot,86,source,.46+.48*alpha,clock*.6)
		if c.style.motif == &"eclipse":
			_sigil(c.foot-Vector2(0,98),107,source,.27+.44*alpha,-clock*.37,1)
		for target: Vector2 in c.targets:
			var r: float = 92-26*c.progress
			var danger := Color("ff654f")
			_sigil(target,r,danger,.8+.2*sin(clock*7),-clock)
			for side in [-1,1]:
				var point := target+Vector2(side*(r+9),0)
				draw_colored_polygon([point,point+Vector2(10*side,-5),point+Vector2(10*side,5)],danger)
	elif c.style.motif in [&"ward",&"bloom",&"sunrise",&"spiral",&"flame",&"seal",&"barrier",&"drain"]:
		_sigil(c.foot,57+9*alpha,tint,.8*alpha,clock*1.5)
		if c.style.motif not in [&"flame",&"seal"]:
			for target: Vector2 in c.targets:
				glow(target,123,tint,.55*alpha,.24)
				_ring(target,65,Color(tint,.7*alpha),2)
	elif c.style.motif == &"sight":
		for target: Vector2 in c.targets:
			_ring(target,75,Color(tint,alpha*.72),2)


func ripple(pulse) -> void:
	var e: BattleEvent = pulse.event
	var t: float = pulse.age
	if e.kind == BattleEvent.PERIODIC_DAMAGE:
		return
	var tint: Color = pulse.style.tint if pulse.style else ICE
	if e.kind == BattleEvent.DEFEAT:
		tint = Color("c5c6ff")
	var a := 1.0-t
	var r := 39+73*(1-a*a)
	var foot: Vector2 = pulse.foot
	if pulse.duration >= 28:
		glow(foot,146,tint,.54*a,.28)
		_ring(foot,r,Color(tint,a*.9),2.6)
		_ring(foot,r*.7,Color(PEARL,a*.55),1.7)
	elif e.kind == BattleEvent.HIT:
		_ring(foot,r*.72,Color(ICE,a*.5),1.8)


func charge(c, clock: float) -> void:
	var tip: Vector2 = c.tip
	var tint: Color = c.style.tint
	var a: float = c.strength
	if a <= .01:
		return
	var motif: StringName = c.style.motif
	var r := 4.0+7.0*a
	if motif in [&"eclipse",&"mortar",&"flame"]:
		r += 8*a
		glow(tip,r*4.2,tint,.92*a)
		for i in 11:
			var f := fposmod(i*.37+clock*.91,1)
			var p := tip + Vector2.from_angle(i*2.4+clock)*r*(.8+2.4*(1-f))
			star(p,1.5+f*2,Color(tint,a*sin(PI*f)),1.6)
		if motif == &"eclipse":
			draw_circle(tip,r,Color(INK,.93*a))
			draw_arc(tip,r,clock*3,clock*3+5.5,40,Color(tint,a),3,true)
			star(tip,r*.8,Color(PEARL,a),1.4)
			return
		draw_circle(tip,r*.85,Color(tint,a))
	elif motif in [&"cut",&"arrow",&"thrust",&"fangs",&"bolt"]:
		r *= .52
	elif motif in [&"bloom",&"sunrise",&"ward",&"spiral",&"seal",&"barrier",&"drain"]:
		for i in 5:
			var f := fposmod(i*.21+clock*.97,1)
			var d := Vector2.from_angle(i*2.4+clock*2)
			star(tip+d*(1-f)*43,3.8,Color(tint,a*sin(f*PI)),1.6)
	glow(tip,r*4.1,tint,a*.86)
	star(tip,r,Color(PEARL,a),1.27)


func _plume(trail: PackedVector2Array, clock: float) -> void:
	# Continuous taper down the actual arc. Thin tongues peel off the core
	# and die out with the spark tips, even when a projectile crosses rows.
	for layer in 3:
		var radius: float = [17.0,11.0,6.0][layer]
		var tint: Color = [Color("ff471f"),Color("ff9422"),Color("fff38b")][layer]
		var last := trail[0]
		var edge := (trail[0]-trail[1]).normalized().orthogonal()*radius
		for i in range(1,trail.size()):
			if trail[i] == trail[i-1]:
				break
			var f := 1.0-i/float(trail.size())
			var normal := (trail[i-1]-trail[i]).normalized().orthogonal()
			var wave := sin(i*.88+clock*22+layer*2)
			var next := trail[i]+normal*wave*(1-f)*14
			var width := normal*radius*f*(1+.18*wave)
			var color := Color(tint,f*(.72+layer*.14))
			draw_colored_polygon([last-edge,last+edge,next+width,next-width],color)
			if layer == 0 and i%2 == 0:
				var pos := trail[i]+normal*(wave*27)
				draw_line(pos,pos+(trail[i-1]-trail[i])*.52,Color(GOLD,f),2,true)
			last = next
			edge = width


func projectile(shot, clock: float) -> void:
	var trail: PackedVector2Array = shot.trail
	var p := trail[0]
	if p == trail[1]:
		return
	var tint: Color = shot.style.tint
	var motif: StringName = shot.style.motif
	var fire := motif in [&"flame",&"mortar"]
	var radius := 14.0 if fire else (6.0 if motif in [&"bolt",&"shatter"] else 3.0)
	if fire:
		_plume(trail,clock)
	else:
		for i in range(trail.size()-1,0,-1):
			var f := 1.0-i/float(trail.size())
			var from := trail[i]
			var to := trail[i-1]
			if from != to:
				draw_line(from,to,Color(tint,f*.55),radius*2.4*f,true)
				draw_line(from,to,Color(PEARL,f*.96),radius*.83*f,true)
	glow(p,5*radius,tint,.88)
	if fire:
		draw_circle(p,radius,Color("ff7826"))
		draw_circle(p,radius*.74,Color("ffcb4b"))
		draw_circle(p,radius*.49,PEARL)
		star(p,radius*1.4,PEARL,.68)
	elif motif == &"seal":
		glow(p,33,tint,.9)
		draw_arc(p,10,clock*5,clock*5+5.5,24,tint,2,true)
		star(p,7,PEARL,1.25)
	elif motif == &"bolt":
		star(p,9,PEARL,.9)
	else:
		var axis := (p-trail[1]).normalized()
		var normal := axis.orthogonal()
		draw_line(p,p-axis*47,INK,5,true)
		draw_line(p,p-axis*46,tint,2,true)
		draw_colored_polygon([p+axis*12,p-axis*5+normal*6,p-axis*2,p-axis*5-normal*6],PEARL)
		for sign_y in [-1,1]:
			draw_line(p-axis*35,p-axis*46+normal*5*sign_y,tint,3,true)


func finisher(point: Vector2, t: float, boss: bool) -> void:
	var ink := Color("ffd47a") if boss else Color("ffecb8")
	var reach := 145. if boss else 82.
	var flash := 1.-smoothstep(0.,.32,t)
	glow(point,reach,ink,.66*flash)
	star(point,reach*.46*flash,Color(PEARL,flash),1.6)
	_sparks(point,t,ink,22 if boss else 10,reach,42.)
	if boss:
		for i in 12:
			var dir := Vector2.from_angle(i*TAU/12.)
			var pos := point+dir*reach*(.32+.68*(1.-pow(1.-t,3.)))
			pos.y -= 48.*t*t
			star(pos,5.*(1.-t),Color(ink,1.-t),1.8)

func _sparks(p: Vector2, t: float, tint: Color, count: int, reach: float, gravity := 24.0) -> void:
	for i in count:
		var axis := Vector2.from_angle(i*2.4+.43)
		var distance := reach*(.58+.42*sin(i*57.3))
		var end := p + axis*(12+distance*(1-(1-t)*(1-t))) + Vector2(0,gravity*t*t)
		var trail := end-axis*(3+distance*.18)*(1-t)
		draw_line(trail,end,Color(tint,1-t*t),1.5+i%3,true)
		draw_rect(Rect2(end.round(),Vector2(2,2)),Color(PEARL,1-t))


func _shield(p: Vector2, r: float, tint: Color, a: float) -> void:
	var shape := PackedVector2Array()
	for uv in [Vector2(0,-1),Vector2(.82,-.68),Vector2(.62,.38),Vector2(0,1),Vector2(-.62,.38),Vector2(-.82,-.68),Vector2(0,-1)]:
		shape.append(p+uv*r)
	draw_colored_polygon(shape,Color(tint,.2*a))
	draw_polyline(shape,Color(tint,a),4,true)
	draw_polyline(shape,Color(PEARL,a),1.4,true)
	draw_line(p-Vector2(0,r*.65),p+Vector2(0,r*.62),Color(tint,a),3,true)
	star(p,r*.5,Color(PEARL,a),1.25)


func _support(p: Vector2, t: float, tint: Color, motif: StringName, clock: float) -> void:
	var a := 1.0-smoothstep(.37,1,t)
	glow(p,116,tint,a*.44,1.16)
	if motif in [&"ward",&"guard"]:
		_shield(p+Vector2(30,3),34+12*sin(t*PI),tint,a)
		_sparks(p,t,tint,12,87,-46)
		return
	for i in 12:
		var phase := fposmod(t*.82+i*.392,1)
		var at := p + Vector2(sin(i*3.71+clock)*54,62-148*phase)
		var size := 3.0+3.5*sin(phase*PI)
		var color := Color(tint,sin(phase*PI)*a)
		if motif == &"spiral":
			at.x = p.x+cos(i*PI+phase*TAU*1.54)*59
			draw_circle(at,size*.59,color)
			star(at,size,Color(PEARL,color.a))
		elif i%3 == 0:
			glow(at,22,tint,color.a)
			draw_line(at-Vector2(size,0),at+Vector2(size,0),color,3)
			draw_line(at-Vector2(0,size),at+Vector2(0,size),color,3)
		else:
			star(at,size*.75,Color(PEARL,color.a),1.6)
	if motif == &"sunrise":
		star(p-Vector2(0,29+40*t),16,Color(GOLD,a),1.35)
		star(p-Vector2(0,29+40*t),9,Color(PEARL,a),1.35)


func _nova(p: Vector2, t: float, tint: Color, motif: StringName) -> void:
	var a := 1.0-smoothstep(.04,.84,t)
	var r := 20+76*(1.0-(1.0-t)*(1.0-t))
	glow(p,150,tint,a*.97)
	_sparks(p,t,tint,24,124,56)
	if a < .01:
		return
	if motif == &"eclipse":
		draw_circle(p,r*.77,Color(INK,.7*a))
		draw_arc(p,r*.75,0,TAU,48,Color(tint,a),4,true)
		for i in 3:
			var x := (i-1)*40
			var end := p+Vector2(x,63)
			_slash(end-Vector2(0,90),-1.45,120-i*16,9,10*a,tint,a)
		star(p,39*a,Color(PEARL,a),2.1)
		return
	draw_arc(p,r,0,TAU,52,Color(tint,a),4,true)
	for i in 11:
		var offset := Vector2.from_angle(i*2.4)*r*.56 + Vector2(0,-42*t*t)
		var flame := p + offset
		var size := (11+sin(i*5.7)*6)*a
		draw_circle(flame,size,Color("fa4a1b",a*.86))
		star(flame,size,Color("ffbc46",a),1.78)
	star(p,r*.85,Color(GOLD,a),1.11)
	star(p,r*.62,Color(PEARL,a),1.11)


func _sigil_hit(p: Vector2, t: float, tint: Color, motif: StringName) -> void:
	var a := 1.0-smoothstep(.42,1,t)
	var r := 32+46*(1.0-t)*(1.0-t)
	glow(p,93,tint,a*.47)
	if motif == &"shatter":
		_sparks(p,t,tint,19,116)
		for i in 9:
			var angle := i*TAU/9
			var at := p+Vector2.from_angle(angle)*(33+68*t)
			draw_arc(at,13,angle-.65,angle+.65,8,Color(tint,a),3,true)
		_slash(p,-.12,88,0,7,tint,a)
		return
	draw_arc(p,r,0,TAU,48,Color(tint,a),3,true)
	if motif == &"seal":
		_slash(p,-PI/4,r*1.41,0,4,tint,a)
	else:
		for i in 4:
			var axis := Vector2.from_angle(i*PI*.5)
			draw_line(p+axis*(r-10),p+axis*(r+15),Color(PEARL,a),3,true)
		star(p,7,Color(tint,a))


func _contact(p: Vector2, t: float, tint: Color, motif: StringName, dir: float, bonus: bool) -> void:
	var a := 1.0-smoothstep(.09,.74,t)
	var r := 38.0+25*smoothstep(0,.27,t)
	if bonus:
		r *= 1.38
	_sparks(p,t,tint,17 if bonus else 8,125 if bonus else 71)
	if a <= .01:
		return
	glow(p,r*1.3,tint,.74*a)
	match motif:
		&"cross", &"double":
			_slash(p,-.85*dir,r*1.25,11,6,tint,a)
			_slash(p+Vector2(0,16 if motif == &"double" else 0),(-.82 if motif == &"double" else .89)*dir,r,10,5,tint,a)
		&"claw", &"fangs":
			for i in 3:
				var s := p+Vector2(i*14-14,0)
				if motif == &"fangs":
					_slash(s-Vector2(0,16),1.42,12,1,4,tint,a)
					_slash(s+Vector2(0,16),-1.42,12,1,4,tint,a)
				else:
					_slash(s,.95,r,13,4,tint,a)
		&"quake":
			_slash(p,1.51,r*1.2,3,13,tint,a)
			_slash(p+Vector2(0,44),.0,r,16,6,tint,a)
		&"thrust", &"arrow", &"bolt", &"dart":
			_slash(p,.06*dir,r*.81,2,4,tint,a)
		&"wave", &"crescent":
			_slash(p,.26*dir,r*1.52,37,9,tint,a)
		_:
			_slash(p,-.78*dir,r,12,5,tint,a)
	star(p,26 if bonus else 13,Color(PEARL,a),1.45)


func revival_circle(foot: Vector2, t: float, tint: Color) -> void:
	var a := 1.0-smoothstep(.5,1.,t)
	_sigil(foot,65.-22.*sin(PI*t),tint,a,t*PI)
	_ring(foot,35.+60.*t,Color(GOLD,a),2.)


func soul(chest: Vector2, t: float, tint: Color, returning := false) -> void:
	# The same trail runs back into the hero, then blooms on contact.
	var u := 1.0-smoothstep(0.,.55,t) if returning else t
	var fade := 1.0-smoothstep(.65,1.,t)
	var core := chest + Vector2(12.*sin(TAU*u),-105.*u)
	for i in 16:
		var phase := i*2.4+u*5.
		var spread := 12.+32.*sin(PI*u)
		var point := core + Vector2(cos(phase)*spread,sin(phase)*23.+(i%5)*9.)
		var a := fade*(.6+.4*cos(phase+t*9.))
		glow(point,12,tint,a*.65)
		star(point,3.+i%4,Color(PEARL,a),1.4)
	var burst := 1.-smoothstep(0.,.28,absf(t-.55) if returning else t)
	glow(core,52.+55.*burst,tint,fade*.85)
	glow(core,23.,PEARL,fade)
	star(core,13.+26.*burst,Color(GOLD if returning else tint,fade),1.65)
	star(core,9.+18.*burst,Color(PEARL,fade),1.65)


func impact(pulse, clock: float) -> void:
	var event: BattleEvent = pulse.event
	var p: Vector2 = pulse.point
	var t: float = pulse.age
	var a := 1.0-smoothstep(.42,1,t)
	if event.kind == BattleEvent.DEFEAT:
		for i in 30:
			var offset := Vector2(sin(i*1.7)*47,cos(i*.54)*52-53*t)
			var s := 3+i%5
			draw_rect(Rect2((p+offset).round(),Vector2(s,s)),Color(ICE,a*.74))
		return
	if event.kind == BattleEvent.PERIODIC_DAMAGE:
		var tick_color: Color = pulse.style.tint if pulse.style else VENOM
		if event.status_icon:
			tick_color = event.status_tint
		for i in 3:
			var offset := Vector2(38+8*sin(i*3.9+clock),i*9-30*t)
			draw_circle(p+offset,3+i,Color(tick_color,a),false,1.7,true)
		return
	var tint: Color = pulse.style.tint if pulse.style else ICE
	var motif: StringName = pulse.style.motif if pulse.style else &"cut"
	var dir := 1.0 if event.actor_id < event.target_id else -1.0
	if motif == &"drain" and event.kind == BattleEvent.HEAL:
		_support(p,t,tint,&"spiral",clock)
	elif motif == &"drain":
		# Particles run back from the struck target toward the caster.
		for i in 14:
			var u := clampf(t*1.65-i*.047,0,1)
			var at := p.lerp(pulse.source,u)+Vector2(0,sin(u*PI)*(sin(i*2.4+u*TAU)*19-45))
			glow(at,16,tint,.65*sin(PI*u))
			star(at,4,Color(PEARL,sin(PI*u)),1.2)
		glow(p,70,tint,a*.55)
	elif motif == &"barrier":
		var radius := 40.+36.*smoothstep(0.,.46,t)
		glow(p,radius*1.5,tint,a*.35)
		draw_arc(p,radius,0,TAU,48,Color(tint,a),3,true)
		for i in 6:
			var angle := i*TAU/6.+t*.5
			star(p+Vector2.from_angle(angle)*radius,6,Color(PEARL,a),1.3)
	elif motif in [&"bloom",&"sunrise",&"spiral",&"ward",&"guard"]:
		_support(p,t,tint,motif,clock)
	elif motif in [&"flame",&"mortar",&"eclipse"]:
		_nova(p,t,tint,motif)
	elif motif in [&"sight",&"seal",&"shatter"]:
		_sigil_hit(p,t,tint,motif)
	else:
		_contact(p,t,tint,motif,dir,event.bonus > 0)
	if event.blocked > 0:
		_shield(p-Vector2(dir*49,0),24,ICE if event.guard_used else GOLD,a)



func _has_prominent(unit: CombatantState) -> bool:
	for status in unit.statuses:
		if status.definition.prominent: return true
	return false
