@tool
extends "res://combat/view/vfx/emblem_component.gd"

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	if ctx.phase == Phase.CAST:
		var wind := ctx.progress
		var center := ctx.source + Vector2(0,-80)
		emblem(canvas,center,18+13*wind,Color(c,smoothstep(0,.18,wind)),true)
		canvas.draw_arc(center,37,-PI/2,TAU*wind-PI/2,40,c,3,true)
		return
	var p := ctx.point
	var u := 1.0-pow(1.0-t,3)
	c.a *= 1.0-smoothstep(.48,1,t)
	var hot := Color(HOT,c.a)
	var n := ctx.targets.size()
	var center := p+Vector2.UP*48 if symbol in [&"mercy",&"scales"] else p
	emblem(canvas,center,31+5*sin(4*PI*t) if symbol == &"lion" else 33-8*u,c,true)
	match symbol:
		&"lion":
			canvas.draw_arc(p,35+46*u,0,TAU,36,Color("ff7050",c.a),3,true)
			for i in canvas.reserve(mini(n,12)):
				var a := p+Vector2((i-(mini(n,12)-1)*.5)*12,45-85*u)
				canvas.draw_line(a,a+Vector2.DOWN*35,c,4,true)
				canvas.star(a,6,hot)
		&"antlers":
			var count := clampi(ctx.event.stacks_applied,1,12) if ctx.event else 1
			for i in count:
				var angle := -PI/2+i*TAU/count
				var axis := Vector2.from_angle(angle)
				var a := p+axis*(94-51*u)
				canvas.draw_line(a+axis*18,a,hot,4,true)
				canvas.draw_arc(p,94-51*u,angle-2.5/count,angle+2.5/count,10,c,4,true)
		&"mercy":
			motes(canvas,center,p+Vector2.DOWN*14,t,c)
			if ctx.event and ctx.event.boosted_heal:
				for side in [-1,1]:
					for i in 5:
						var a := p+Vector2(side*(14+i*5),12-i*5)
						var b := a+Vector2(side*(38+6*i),-14-i*11)*u
						canvas.draw_line(a,b,c,9-i,true)
						canvas.draw_line(a,b,hot,2,true)
		&"scales":
			for ally in ctx.targets: motes(canvas,ally,center,minf(1,t*3),c,2)
			var width := (5+minf(n,8)*2)*smoothstep(.13,.29,t)
			if width > .1:
				canvas.draw_line(center+Vector2.DOWN*23,p+Vector2.DOWN*44,c,width*2,true)
				canvas.draw_line(center+Vector2.DOWN*23,p+Vector2.DOWN*44,hot,width,true)
				canvas.star(p,22+width,hot)
		&"rift":
			if ctx.event and ctx.event.interrupted_id:
				for i in 9:
					var d := Vector2.from_angle(i*TAU/9)
					canvas.draw_line(p+d*(14+u*25),p+d*(18+u*48),c,4,true)
				motes(canvas,p,ctx.source,t,c,6)
