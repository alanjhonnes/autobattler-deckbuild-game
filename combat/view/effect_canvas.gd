@tool
extends Node2D

## Both field layers use the same logical coordinates as projected feet.
## Their horizontal offset is the extra scenery visible on each side.
const ICE := Color("adeaff")
const GOLD := Color("ffdc7d")
const VENOM := Color("aeed68")
const INK := Color("100e24")
const PEARL := Color("fffbea")
const CROWD_THRESHOLD := 5

var halo := GradientTexture2D.new()
var artwork := Transform2D.IDENTITY


var runtime: VisualEffectRuntime
var clock: float:
	get: return runtime.clock
var _star := PackedVector2Array()
var _stroke := PackedVector2Array()
var _shield_path := PackedVector2Array()
var _vertices := PackedVector2Array()
var _indices := PackedInt32Array()
var _colors := PackedColorArray()

func reserve(count: int) -> int:
	return runtime.reserve(count)

func paint(ctx: VisualEffectContext, layer: VisualComponent.Layer) -> void:
	_phase(ctx,ctx.profile,layer)
	if ctx.overlays.is_empty(): return
	var original := ctx.tint
	for overlay in ctx.overlays:
		ctx.tint = overlay.tint
		_phase(ctx,ctx.phase_for(overlay),layer)
	ctx.tint = original

func _phase(ctx: VisualEffectContext, phase: VisualPhase, layer: VisualComponent.Layer) -> void:
	if not phase: return
	for part in phase.components:
		if part.layer != layer or part is LightEffect or not runtime.enabled(part): continue
		var t := part.progress(ctx)
		if t < 0: continue
		var factor := part.scale * runtime.art_scale
		var transform_needed := factor != 1 or part.rotation != 0 or part.offset != Vector2.ZERO
		if transform_needed:
			var pivot := part.position(ctx)
			artwork = Transform2D(part.rotation,Vector2.ONE*factor,0,Vector2.ZERO)
			artwork.origin = pivot + part.offset - artwork.basis_xform(pivot)
			draw_set_transform_matrix(artwork)
		part.paint(self,ctx,t,part.tint(ctx,t))
		if transform_needed:
			artwork = Transform2D.IDENTITY
			draw_set_transform_matrix(artwork)


func _ready() -> void:
	_star.resize(8)
	_stroke.resize(24)
	_shield_path.resize(7)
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
	for i in 8:
		var ray := Vector2.from_angle(i*PI/4)
		ray.y *= aspect
		_star[i] = p+ray*(length if i%2 == 0 else length*.26)
	draw_colored_polygon(_star,color)


func _slash(p: Vector2, angle: float, length: float, bend: float, width: float, tint: Color, alpha: float) -> void:
	if width < .1 or alpha < .01:
		return
	# Build both edges of a tapered, curved stroke. The hot edge is narrower.
	var axis := Vector2.from_angle(angle)
	var normal := axis.orthogonal()
	for layer in 2:
		for i in 24:
			var u := (i if i < 13 else 24-i)/6.0 - 1.0
			var offset := width * (1.0 if layer == 0 else .34) * (1 if i < 13 else -1)
			var h := (bend+offset) * (1.0-u*u)
			_stroke[i] = p+axis*length*u+normal*(h-bend)
		draw_colored_polygon(_stroke,Color(tint if layer == 0 else PEARL,alpha*(.78 if layer == 0 else 1.0)))


# Move the head and tail independently. Sample both sides at identical
# positions along the blade so even a torn edge cannot cross the cutting edge.
func blade(p: Vector2, angle: float, facing: float, reach: float, bend: float, width: float,
		tint: Color, t: float, sweep: float, ragged: float) -> void:
	var head := lerpf(.53,1.0,1.0-pow(1.0-minf(t/sweep,1.0),2))
	var tail := .95*smoothstep(sweep*.5,1.0,t)
	var a := tint.a*(1.0-smoothstep(sweep*.8,1.0,t))
	if a < .01: return
	var axis := Vector2.from_angle(angle)
	var normal := axis.orthogonal()
	axis.x *= facing
	normal.x *= facing
	var path := PackedVector2Array()
	path.resize(48)
	var hot := tint.lerp(PEARL,.75)
	for layer in 4:
		for i in 25:
			var f := i/24.0
			var u := lerpf(tail,head,f)*2-1
			var at := p+axis*reach*u-normal*bend*u*u
			var taper := sin(PI*f)*width
			var tear := ragged*(.45+.55*sin(i*4.58))
			var inner := 0.0
			var outer := 0.0
			match layer:
				0: # Colored wake with an uneven back edge.
					inner = -.48
					outer = 1.5+tear*2.4
				1:
					inner = -.36
					outer = .82+tear
				2:
					inner = -.38
					outer = .18
				3: # A hairline separated from the outer edge.
					inner = -.91
					outer = -.79
			path[i] = at+normal*inner*taper
			if i > 0 and i < 24: path[48-i] = at+normal*outer*taper
		var shade := tint if layer < 2 else hot
		if layer == 2: shade = PEARL
		draw_colored_polygon(path,Color(shade,a*(.38 if layer == 0 else .97)))
	var tip := head*2-1
	var end := p+axis*reach*tip-normal*bend*tip*tip
	glow(end,34,tint,.68*a)
	star(end,10*a,Color(PEARL,a),1.55)


# Absolute trajectories keep a paused or stepped preview deterministic.
func fragments(p: Vector2, t: float, tint: Color, part: SparkEffect, facing: float, seed_angle: float, ctx: VisualEffectContext) -> void:
	var bonus := ctx.bonus()
	var reach := part.bonus_velocity if bonus and part.bonus_velocity else part.velocity
	var amount := part.bonus_count if bonus and part.bonus_count else part.count
	if part.shape == SparkEffect.Shape.EMBER and ctx.initial_impacts >= CROWD_THRESHOLD:
		amount = mini(amount,9)
		reach *= .72
	var a := tint.a*(1.0-smoothstep(.45,1,t))
	if a < .01: return
	if part.shape == SparkEffect.Shape.DROPLET:
		# The splash itself must survive even with no particle allowance.
		var rise := 1.0-pow(1.0-t,3)
		var base := p+Vector2(0,34-42*rise+35*t*t)
		glow(base,79,tint,.64*a)
		_ring(base,15+58*rise,Color(tint,a),3.5*a,.36)
		for side: float in [-1.0,1.0]:
			var edge := Vector2(side*(20+44*rise),-48*rise)
			var lip := base+edge
			var crest := base+Vector2(side*17,-67)*rise
			var curl := base+Vector2(side*39,-21)*rise
			if rise > .01:
				draw_colored_polygon(PackedVector2Array([base,crest,curl,lip,base+edge*.34+Vector2(0,18)]),Color(tint,.63*a))
			_slash(base+edge*.52,edge.angle(),edge.length()*.55,side*14,5*a,tint,a)
			draw_circle(crest,4*a,Color(PEARL,a))
		star(base-Vector2(0,21),13*a,Color(PEARL,a),1.55)
	for i in reserve(amount):
		var phase := seed_angle+i*2.39996
		var theta := part.direction+part.spread*(fposmod(phase/TAU,1.0)-.5)
		var axis := Vector2.from_angle(theta)
		var speed := reach*(.72+.28*sin(i*17.73+seed_angle))
		var drift := part.origin_span*sin(phase*3.7)+axis*speed*t*(1.75-.75*t)
		drift.x *= facing
		axis.x *= facing
		var at := p+drift+Vector2(0,part.gravity*t*t)
		var size := (2.8+1.4*sin(i*13.5))*a
		var bright := Color(PEARL,a)
		var shade := Color(tint,a)
		match part.shape:
			SparkEffect.Shape.SHARD:
				# At the end of the fade a subpixel kite can collapse to a line.
				if size < .5: continue
				axis = axis.rotated(.26*sin(phase)*t)
				var wing := axis.orthogonal()*size*.6
				var back := at-axis*(7+speed*.19)*(1.0-t)
				draw_colored_polygon(PackedVector2Array([back,at+wing,at+axis*size,at-wing]),shade)
				draw_line(back,at,bright,1.1)
			SparkEffect.Shape.EMBER:
				glow(at,5*size,tint,.72*a)
				draw_line(at-axis*size*3.5,at,Color(GOLD,a),size)
				draw_circle(at,size*.5,bright)
			SparkEffect.Shape.DROPLET:
				draw_circle(at,size*1.35,shade)
				draw_circle(at-Vector2.ONE*size*.33,size*.57,bright)
			SparkEffect.Shape.GLINT:
				glow(at,18,tint,.65*a)
				star(at,2*size,bright,1.4)


func simple_contact(ctx: VisualEffectContext, covered: bool) -> void:
	var a := 1.0-minf(1,ctx.age)
	# Do not layer another silhouette over a detailed hit at the same point.
	if not covered and ctx.profile:
		for part in ctx.profile.components:
			if part is SlashEffect and part.sweep > 0:
				var sign_x := -1.0 if ctx.source.x > ctx.point.x else 1.0
				for i in mini(part.count,2):
					var at: Vector2 = ctx.point+part.spacing*(i-(part.count-1)*.5)
					_slash(at,part.angle*sign_x,50*part.length,part.bend,5,ctx.tint,a)
				return
			if part is ExplosionEffect and part.flame_front:
				star(ctx.point,part.radius*.55*a,Color(GOLD,a))
				return
			if part is SparkEffect and part.shape == SparkEffect.Shape.DROPLET:
				_ring(ctx.point,20+40*ctx.age,Color(ctx.tint,a),2,.45)
				return
	glow(ctx.point,24,ctx.tint,.4*a)


func fire_burst(p: Vector2, t: float, tint: Color, radius: float, initial_impacts: int) -> void:
	var a := tint.a*(1.0-smoothstep(.14,.86,t))
	if a < .01: return
	var crowded := initial_impacts >= CROWD_THRESHOLD
	if crowded:
		radius *= .68
		a *= .82
	var r := radius*(.25+.75*(1.0-pow(1.0-t,6)))
	var center := p-Vector2(0,31*t*t)
	glow(center,r*1.65,tint,.91*a)
	# Each front is a triangle fan. Reuse the trail buffers and submit all
	# four fronts in one draw, with a warmer inside and a cooling rim.
	var steps := 24 if crowded else 48
	const HEAT := [Color("a92c26"),Color("ff5916"),Color("ffb42c"),PEARL]
	_vertices.resize(4*(steps+1))
	_colors.resize(_vertices.size())
	_indices.resize(4*steps*3)
	for layer in 4:
		var scale_factor := 1.0-layer*(.18+.14*t)
		var start := layer*(steps+1)
		_vertices[start] = center
		_colors[start] = Color(PEARL,a)
		for i in steps:
			var angle := TAU*i/steps
			var wave := sin(angle*7+t*5+layer*.6)+.61*cos(angle*11-t*8)+.43*sin(angle*19)
			var ray := Vector2.from_angle(angle)
			ray.y *= .86
			var j := start+1+i
			_vertices[j] = center+ray*r*scale_factor*(1.0+.15*wave)
			_colors[j] = Color(HEAT[layer],a*(.59+.12*layer))
			var k := (layer*steps+i)*3
			_indices[k] = start
			_indices[k+1] = j
			_indices[k+2] = start+1+(i+1)%steps
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_indices,_vertices,_colors)
	for i in (0 if crowded else 7):
		var axis := Vector2.from_angle(i*TAU/7+t*.52)
		var at := center+axis*r*(.69+.55*t)
		var side := axis.orthogonal()*r*.16
		var tip := at+axis*r*(.36+.17*sin(i*3.8))-side*(1.0+t)
		draw_colored_polygon(PackedVector2Array([at-side,at+side,at+axis*r*.21,tip]),Color(GOLD,a*.85))
	star(center,r*.82*(1.0-t),Color(PEARL,a),.74)

func _ring(p: Vector2, radius: float, color: Color, width: float, squash := .25) -> void:
	draw_set_transform_matrix(artwork * Transform2D(0,Vector2(1,squash),0,p))
	draw_arc(Vector2.ZERO,radius,0,TAU,64,color,width,true)
	draw_set_transform_matrix(artwork)


func _sigil(p: Vector2, r: float, tint: Color, alpha: float, rotation_angle: float, squash := .25, rays := 12) -> void:
	glow(p,r*1.65,tint,.36*alpha,squash)
	_ring(p,r,Color(tint,.8*alpha),2.3,squash)
	_ring(p,r-7,Color(tint,.54*alpha),1.2,squash)
	var shape := Vector2(1,squash)
	for i in rays:
		var axis := Vector2.from_angle(rotation_angle+i*TAU/rays)
		var s := p+axis*r*shape
		var normal := axis.orthogonal()*shape
		if i%3 == 0:
			var a := axis*9*shape
			draw_colored_polygon([s-a,s+normal*4,s+a,s-normal*4],Color(tint,alpha))
			draw_circle(s,1.8,Color(PEARL,alpha))
		else:
			draw_line(s-axis*10*shape,s-axis*4*shape,Color(tint,alpha),2,true)


func _firefly(i: int, time: float, travel: float, tint: Color) -> void:
	# Near insects drift faster across the frame. Two beats give each
	# one a long glide, a short hover and a pulse of light of its own.
	var depth := fposmod(i*.38197,1.)
	var phase := time*(.71+.079*(i%6))+i*2.47
	var drift := Vector2(sin(phase)*27+sin(phase*2.1)*7,cos(phase*.83)*14+sin(phase*2.32)*6)
	var x := fposmod(149.37*i+drift.x-travel*(.18+depth*.68),1280)
	var y := 136+depth*157+sin(i*18.17)*44+drift.y
	var p := Vector2(x,y)
	var beat := .5+.5*sin(phase*2.08+sin(i+time*.67))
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


func motes(time: float, travel: float, level, bank_offset: float) -> void:
	for i in level.pollen:
		var t := fposmod(i*.38197+time*(.052+.009*(i%5)),1)
		var x := fposmod(i*239.61+sin(time*.7+i)*18+86*t-travel,1280)
		var p := Vector2(x,76+283*t)
		glow(p,1.7,Color("fff2bb"),.83*sin(PI*t),1.58)
		if minf(x,1280-x)<position.x:
			glow(p+Vector2(1280 if x<640 else -1280,0),1.7,Color("fff2bb"),.83*sin(PI*t),1.58)
	for i: int in level.fireflies:
		if level.firefly_tint.a > 0:
			_firefly(i,time,travel,level.firefly_tint)
			continue
		var phase := time*(.27+.09*(i%5))+i*1.931
		var p := Vector2(fposmod(147.63*i+sin(phase)*18-travel*.36,1280),239+sin(i*18.17)*76+cos(phase)*17)
		var brightness := pow(.5+.5*sin(phase*2.4),2.0)
		var tint := Color("ffd785") if i%3 == 0 else ICE
		glow(p,13,tint,brightness*.56)
		draw_rect(Rect2(p.round(),Vector2(2,2)),Color(tint,brightness))
	for lamp: float in level.ember_sources:
		for i in 6:
			var t := fposmod(time*.47+i*.172+lamp*.003,1)
			var p := Vector2(fposmod(lamp-bank_offset+sin(i*5.6+time*2)*19+19*t,1280),206-t*81)
			draw_rect(Rect2(p.round(),Vector2(2,3)),Color(GOLD,sin(t*PI)*.85))


func footing(p: Vector2, tint: Color, ailment: Color, focused: bool, grid := false) -> void:
	if tint.a:
		_ring(p,60,Color(tint,.72),2.4)
		for i in 3:
			var phase := clock*1.75+TAU*i/3
			var gem := p+Vector2(cos(phase)*60,sin(phase)*15)
			glow(gem,18,tint,.7)
			star(gem,4,PEARL,1.5)
	if focused:
		_ring(p,42 if grid else 67,Color("76fcd9"),2.5)
	if ailment.a:
		for i in 4:
			var f := fposmod(clock*.9+i*.267,1)
			var b := p+Vector2((46+8*sin(clock*4+i))*(1 if i<2 else -1),-f*63)
			draw_circle(b,2.5+i*.45,Color(ailment,.72*sin(f*PI)),false,1.4,true)


func warning(c: VisualEffectContext, seen: Dictionary) -> void:
	_sigil(c.foot,86,c.tint,.46+.48*c.strength,clock*.6)
	for target in c.targets:
		# Simultaneous warnings for a single recipient share one ground glyph.
		if seen.has(target): continue
		seen[target] = true
		var r: float = 92-26*c.progress
		var danger := Color("ff654f")
		_sigil(target,r,danger,.8+.2*sin(clock*7),-clock)
		for side in [-1,1]:
			var point := target+Vector2(side*(r+9),0)
			draw_colored_polygon([point,point+Vector2(10*side,-5),point+Vector2(10*side,5)],danger)

func circle_charge(ctx: VisualEffectContext, tint: Color, shape: int, radius: float) -> void:
	var a := ctx.strength * tint.a
	if shape != CastingCircleEffect.Shape.TARGETS:
		_sigil(ctx.foot,radius+9*a,tint,.8*a,clock*1.5)
	if shape == CastingCircleEffect.Shape.CASTER: return
	for target in ctx.targets:
		if shape == CastingCircleEffect.Shape.ALLIES: glow(target,123,tint,.55*a,.24)
		_ring(target,radius+(8 if shape == CastingCircleEffect.Shape.ALLIES else 0),Color(tint,.7*a),2)


func ripple(pulse: VisualEffectContext, foot: Vector2, t: float, tint: Color, radius: float, expansion: float) -> void:
	var a := 1.0-t
	var r := radius+expansion*(1-a*a)
	a *= tint.a
	if pulse.duration >= 28:
		glow(foot,146,tint,.54*a,.28)
		_ring(foot,r,Color(tint,a*.9),2.6)
		_ring(foot,r*.7,Color(PEARL,a*.55),1.7)
	elif pulse.event and pulse.event.kind == BattleEvent.HIT:
		_ring(foot,r*.72,Color(ICE,a*.5),1.8)


func charge(c: VisualEffectContext, tip: Vector2, tint: Color, shape: int, count: int) -> void:
	var a := c.strength * tint.a
	if a <= .01: return
	var r := 4.0+7.0*a
	if shape in [ChargeEffect.Shape.FLAME,ChargeEffect.Shape.ECLIPSE]:
		r += 8*a
		glow(tip,r*4.2,tint,.92*a)
		for i in reserve(count):
			var f := fposmod(i*.37+clock*.91,1)
			var p := tip + Vector2.from_angle(i*2.4+clock)*r*(.8+2.4*(1-f))
			star(p,1.5+f*2,Color(tint,a*sin(PI*f)),1.6)
		if shape == ChargeEffect.Shape.ECLIPSE:
			draw_circle(tip,r,Color(INK,.93*a))
			draw_arc(tip,r,clock*3,clock*3+5.5,40,Color(tint,a),3,true)
			star(tip,r*.8,Color(PEARL,a),1.4)
			return
		draw_circle(tip,r*.85,Color(tint,a))
	elif shape == ChargeEffect.Shape.SMALL:
		r *= .52
	elif shape == ChargeEffect.Shape.MAGIC:
		for i in reserve(count):
			var f := fposmod(i*.21+clock*.97,1)
			var d := Vector2.from_angle(i*2.4+clock*2)
			star(tip+d*(1-f)*43,3.8,Color(tint,a*sin(f*PI)),1.6)
	glow(tip,r*4.1,tint,a*.86)
	star(tip,r,Color(PEARL,a),1.27)


const FIRE_COLORS := [Color("ff471f"),Color("ff9422"),Color("fff38b")]
const FIRE_WIDTHS := [1.21,.79,.43]

## Submit the connected strips in one indexed draw. Repeated samples at
## launch produce zero-area triangles, never a self-intersecting polygon.
func ribbon(ctx: VisualEffectContext, tint: Color, plume: bool, width: float, turbulence: float, taper: float) -> void:
	var trail := ctx.trail
	if trail[0] == trail[1]: return
	var n := trail.size()
	var layers := 3 if plume else 2
	var size := n*layers*2
	if _vertices.size() != size:
		_vertices.resize(size)
		_colors.resize(size)
	_indices.resize((n-1)*layers*6)
	var cursor := 0
	for layer in layers:
		var radius := width * (float(FIRE_WIDTHS[layer]) if plume else (1.2 if layer == 0 else .415))
		var paint_color: Color = FIRE_COLORS[layer] if plume else (tint if layer == 0 else PEARL)
		var opacity := tint.a * ((.72+layer*.14) if plume else (.55 if layer == 0 else .96))
		var normal := (trail[0]-trail[1]).normalized().orthogonal()
		for i in n:
			if i and trail[i-1] != trail[i]:
				normal = (trail[i-1]-trail[i]).normalized().orthogonal()
			var f := pow(1.0-i/float(n),taper)
			var wave := sin(i*.88+clock*22+layer*2) if plume else 0.0
			var at := trail[i]+normal*wave*(1-f)*turbulence
			var edge := normal*radius*f*(1+.18*wave)
			var j := 2*(n*layer+i)
			_vertices[j] = at-edge
			_vertices[j+1] = at+edge
			_colors[j] = Color(paint_color,opacity*f)
			_colors[j+1] = _colors[j]
			if not i: continue
			_indices[cursor] = j-2
			_indices[cursor+1] = j-1
			_indices[cursor+2] = j
			_indices[cursor+3] = j
			_indices[cursor+4] = j-1
			_indices[cursor+5] = j+1
			cursor += 6
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_indices,_vertices,_colors)


func body(shot: VisualEffectContext, p: Vector2, tint: Color, shape: int, radius: float) -> void:
	var trail := shot.trail
	if trail.size() < 2 or p == trail[1]: return
	glow(p,5*radius,tint,.88)
	if shape == ProjectileBodyEffect.Shape.FIRE:
		draw_circle(p,radius,Color("ff7826"))
		draw_circle(p,radius*.74,Color("ffcb4b"))
		draw_circle(p,radius*.49,PEARL)
		star(p,radius*1.4,PEARL,.68)
	elif shape == ProjectileBodyEffect.Shape.SEAL:
		glow(p,33,tint,.9)
		draw_arc(p,10,clock*5,clock*5+5.5,24,tint,2,true)
		star(p,7,PEARL,1.25)
	elif shape == ProjectileBodyEffect.Shape.STAR:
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

func _sparks(p: Vector2, t: float, tint: Color, count: int, reach: float, gravity := 24.0, spread := TAU) -> void:
	for i in reserve(count):
		var axis := Vector2.from_angle(fposmod(i*2.4+.43,TAU)*spread/TAU)
		var distance := reach*(.58+.42*sin(i*57.3))
		var end := p + axis*(12+distance*(1-(1-t)*(1-t))) + Vector2(0,gravity*t*t)
		var trail := end-axis*(3+distance*.18)*(1-t)
		draw_line(trail,end,Color(tint,tint.a*(1-t*t)),1.5+i%3,true)
		draw_rect(Rect2(end.round(),Vector2(2,2)),Color(PEARL,1-t))


const SHIELD := [Vector2(0,-1),Vector2(.82,-.68),Vector2(.62,.38),Vector2(0,1),Vector2(-.62,.38),Vector2(-.82,-.68),Vector2(0,-1)]
func _shield(p: Vector2, r: float, tint: Color, a: float) -> void:
	for i in SHIELD.size():
		_shield_path[i] = p+SHIELD[i]*r
	draw_colored_polygon(_shield_path,Color(tint,.2*a))
	draw_polyline(_shield_path,Color(tint,a),4,true)
	draw_polyline(_shield_path,Color(PEARL,a),1.4,true)
	draw_line(p-Vector2(0,r*.65),p+Vector2(0,r*.62),Color(tint,a),3,true)
	star(p,r*.5,Color(PEARL,a),1.25)


func _support(p: Vector2, t: float, tint: Color, shape: int, time: float, count: int) -> void:
	var a := tint.a * (1.0-smoothstep(.37,1,t))
	glow(p,116,tint,a*.44,1.16)
	if shape == SupportEffect.Shape.WARD:
		_shield(p+Vector2(30,3),34+12*sin(t*PI),tint,a)
		_sparks(p,t,tint,12,87,-46)
		return
	for i in reserve(count):
		var phase := fposmod(t*.82+i*.392,1)
		var at := p + Vector2(sin(i*3.71+time)*54,62-148*phase)
		var size := 3.0+3.5*sin(phase*PI)
		var color := Color(tint,sin(phase*PI)*a)
		if shape == SupportEffect.Shape.SPIRAL:
			at.x = p.x+cos(i*PI+phase*TAU*1.54)*59
			draw_circle(at,size*.59,color)
			star(at,size,Color(PEARL,color.a))
		elif i%3 == 0:
			glow(at,22,tint,color.a)
			draw_line(at-Vector2(size,0),at+Vector2(size,0),color,3)
			draw_line(at-Vector2(0,size),at+Vector2(0,size),color,3)
		else:
			star(at,size*.75,Color(PEARL,color.a),1.6)
	if shape == SupportEffect.Shape.SUNRISE:
		star(p-Vector2(0,29+40*t),16,Color(GOLD,a),1.35)
		star(p-Vector2(0,29+40*t),9,Color(PEARL,a),1.35)


func _nova(p: Vector2, t: float, tint: Color, eclipse: bool, radius: float, count: int) -> void:
	var a := tint.a * (1.0-smoothstep(.04,.84,t))
	var r := 20+radius*(1.0-(1.0-t)*(1.0-t))
	glow(p,150,tint,a*.97)
	if a < .01:
		return
	if eclipse:
		draw_circle(p,r*.77,Color(INK,.7*a))
		draw_arc(p,r*.75,0,TAU,48,Color(tint,a),4,true)
		for i in 3:
			var x := (i-1)*40
			var end := p+Vector2(x,63)
			_slash(end-Vector2(0,90),-1.45,120-i*16,9,10*a,tint,a)
		star(p,39*a,Color(PEARL,a),2.1)
		return
	draw_arc(p,r,0,TAU,52,Color(tint,a),4,true)
	for i in reserve(count):
		var offset := Vector2.from_angle(i*2.4)*r*.56 + Vector2(0,-42*t*t)
		var flame := p + offset
		var size := (11+sin(i*5.7)*6)*a
		draw_circle(flame,size,Color("fa4a1b",a*.86))
		star(flame,size,Color("ffbc46",a),1.78)
	star(p,r*.85,Color(GOLD,a),1.11)
	star(p,r*.62,Color(PEARL,a),1.11)


func _sigil_hit(p: Vector2, t: float, tint: Color, shape: int) -> void:
	var a := tint.a * (1.0-smoothstep(.42,1,t))
	if shape == SigilHitEffect.Shape.BARRIER:
		var radius := 40.+36.*smoothstep(0.,.46,t)
		glow(p,radius*1.5,tint,a*.35)
		draw_arc(p,radius,0,TAU,48,Color(tint,a),3,true)
		for i in reserve(6):
			var angle := i*TAU/6.+t*.5
			star(p+Vector2.from_angle(angle)*radius,6,Color(PEARL,a),1.3)
		return
	var r := 32+46*(1.0-t)*(1.0-t)
	glow(p,93,tint,a*.47)
	if shape == SigilHitEffect.Shape.SHATTER:
		_sparks(p,t,tint,19,116)
		for i in 9:
			var angle := i*TAU/9
			var at := p+Vector2.from_angle(angle)*(33+68*t)
			draw_arc(at,13,angle-.65,angle+.65,8,Color(tint,a),3,true)
		_slash(p,-.12,88,0,7,tint,a)
		return
	draw_arc(p,r,0,TAU,48,Color(tint,a),3,true)
	if shape == SigilHitEffect.Shape.SEAL:
		_slash(p,-PI/4,r*1.41,0,4,tint,a)
	else:
		for i in 4:
			var axis := Vector2.from_angle(i*PI*.5)
			draw_line(p+axis*(r-10),p+axis*(r+15),Color(PEARL,a),3,true)
		star(p,7,Color(tint,a))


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


func defeat(p: Vector2, t: float) -> void:
	for i in reserve(30):
		var offset := Vector2(sin(i*1.7)*47,cos(i*.54)*52-53*t)
		var s := 3+i%5
		draw_rect(Rect2((p+offset).round(),Vector2(s,s)),Color(ICE,.74*(1-smoothstep(.42,1,t))))


func aura(ctx: VisualEffectContext, p: Vector2, tint: Color, shape: int, radius: float, count: int) -> void:
	if shape == AuraEffect.Shape.CHARGES: count = mini(count,ctx.uses)
	for i in reserve(count):
		var angle := clock*1.6 + TAU*i/count
		var at := p + Vector2(radius*cos(angle),radius*.4*sin(angle))
		var alpha := tint.a * (.72+.28*cos(angle))
		if shape == AuraEffect.Shape.RISING:
			var f := fposmod(i/float(count)+clock*.67,1)
			at = p+Vector2(sin(angle)*radius,45-92*f)
			alpha = tint.a*sin(f*PI)
		glow(at,15,tint,alpha)
		star(at,4,Color(PEARL,alpha),1.35)
