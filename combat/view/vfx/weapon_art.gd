@tool
extends "res://combat/view/vfx/emblem_component.gd"

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var tip := ctx.tip
	var grip := ctx.grip
	var axis := (tip-grip).normalized()
	var side := axis.orthogonal()
	var physical := symbol in [&"hone",&"vial"]
	if ctx.phase == Phase.CONTACT:
		c.a *= 1.0-smoothstep(.35,1,t)
		if ctx.event and ctx.event.origin == BattleEvent.Origin.STATUS:
			_strike(canvas,ctx,t,c)
			return
		canvas.glow(tip,43,c,c.a*.65)
		canvas.star(tip,16*(1-t),Color(HOT,c.a))
		Art.draw(canvas,symbol,tip+Vector2(25,-10-24*t),18,c)
		return
	if ctx.phase == Phase.CAST:
		var cursor := grip.lerp(tip,ctx.progress)
		if not physical and ctx.target != ctx.source:
			cursor = tip.lerp(ctx.target,smoothstep(.25,1,ctx.progress))
		if physical:
			if symbol == &"hone":
				canvas.draw_line(cursor-side*12,cursor+side*12,INK,10,true)
				canvas.draw_line(cursor-side*12,cursor+side*12,c,6,true)
				for i in canvas.reserve(4):
					var d := Vector2.from_angle(i*1.8)
					canvas.draw_line(cursor,cursor+d*(8+12*sin(i+30*t)),HOT,1.6,true)
			else:
				Art.draw(canvas,symbol,cursor+Vector2(5,-32),15,c)
				canvas.draw_circle(cursor+Vector2.UP*(21*fposmod(1-t*5,1)),3,c)
		else:
			for i in 3:
				var a := TAU*(t*2+i/3.0)
				var orb := cursor+Vector2(cos(a)*21,sin(a)*9)
				canvas.glow(orb,25,c,.82)
				canvas.star(orb,7,c)
		return
	# A solid physical edge remains visible inside the translucent magical outline.
	if physical:
		var a := grip+side*2
		var b := tip+side*2
		canvas.draw_line(a,b,Color(INK,.78),5,true)
		canvas.draw_line(a,b,c,3.4,true)
		if symbol == &"hone":
			canvas.star(a.lerp(b,t),9*sin(t*PI),HOT)
		else:
			canvas.draw_circle(b+Vector2.DOWN*t*20,4,Color(c,1-t))
			canvas.draw_circle(a.lerp(b,.64)+Vector2.DOWN*2,3,c)
	else:
		canvas.glow(tip,32+6*sin(t*TAU),c,.58)
		for sign_dir in [-1,1]:
			var delta: Vector2 = side*sign_dir*9
			canvas.draw_line(grip+delta*.55,tip+delta,Color(c,.75),2.6,true)
		for i in canvas.reserve(3):
			var u := fposmod(t+i/3.0,1)
			var p := grip.lerp(tip,u)+side*(9*sin(TAU*u+t*TAU))
			match symbol:
				&"brand":
					var plume := Vector2(sin(t*TAU+i)*6,-10-22*u)
					canvas.draw_line(p,p+plume,c,4,true)
					canvas.draw_line(p,p+plume*.55,Color("ffcd4d"),6,true)
					canvas.star(p,5,Color(HOT,1-u))
				&"holy_edge":
					canvas.draw_line(p-side*5,p+side*5,c,2,true)
					canvas.draw_line(p-axis*4,p+axis*4,c,2,true)
				&"fangs":
					canvas.draw_line(p,grip.lerp(tip,minf(1,u+.24)),c,2,true)
					canvas.draw_circle(p,3,c)
				_: canvas.star(p,6,c)
	if ctx.strength > 0:
		canvas._slash(tip-axis*(4 if physical else 13),axis.angle()+PI*.5,53*ctx.strength,12,3 if physical else 9,c,.8*ctx.strength)

func _strike(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := ctx.point
	if ctx.event.kind == BattleEvent.HEAL:
		if ctx.event.amount <= 0: return
		var origin := ctx.original if symbol == &"sunblade" else ctx.source
		var count := clampi(ctx.event.amount,1,6) if symbol == &"fangs" else 3
		motes(canvas,origin,p,t,c,count)
		canvas.star(p,17*(1-t),c)
		return
	match symbol:
		&"hone": canvas._slash(p,-.66,64,8,4,c,c.a)
		&"holy_edge":
			canvas.draw_line(p+Vector2.UP*30,p+Vector2.DOWN*30,c,5,true)
			canvas.draw_line(p+Vector2(-18,-8),p+Vector2(18,-8),c,4,true)
		&"fangs":
			for side in [-1,1]:
				canvas.draw_line(p+Vector2(side*10,-23),p+Vector2(side*7,9),c,4,true)
		_:
			for i in canvas.reserve(6):
				var d := Vector2.from_angle(i*TAU/6)
				var at := p+d*(6+33*t)+Vector2.DOWN*t*(22 if symbol == &"vial" else -38)
				if symbol == &"vial": canvas.draw_circle(at,4*(1-t),c)
				else: canvas.star(at,9*(1-t),c,1.5)
