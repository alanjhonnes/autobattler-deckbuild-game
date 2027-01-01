@tool
extends "res://combat/view/vfx/emblem_component.gd"

## Use a common clock and fixed lanes so simultaneous and staggered grants stay apart.
@export_range(0,3) var lane := 0
@export var empowered := false

func orbit(center: Vector2, clock: float) -> Vector2:
	var angle := clock*1.55+lane*PI/2
	return center+Vector2(67*cos(angle),-31+43*sin(angle))

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	if not empowered:
		var p := orbit(ctx.point,canvas.clock)
		if ctx.phase == Phase.PERSISTENT:
			emblem(canvas,p,16,c)
			for i in mini(ctx.uses,4):
				var pip := p+Vector2(9*(i-(ctx.uses-1)*.5),19)
				canvas.draw_circle(pip,4,INK)
				canvas.draw_circle(pip,3,c)
		else:
			var u := 1.0-pow(1.0-t,3)
			canvas.draw_arc(p,18+31*u,0,TAU,28,Color(c,1-t),3,true)
			Art.draw(canvas,symbol,ctx.point.lerp(p,u),27-11*u,Color(c,1-t))
		return
	match ctx.phase:
		Phase.CAST:
			var u := smoothstep(0,.74,ctx.progress)
			var p := orbit(ctx.source,canvas.clock).lerp(ctx.tip,u)
			canvas.glow(p,24,c,.68)
			Art.draw(canvas,symbol,p,16-6*u,c)
			if symbol == &"hourglass":
				for i in 3:
					var ghost := ctx.tip.lerp(ctx.source,(i+1)*.17)
					canvas.draw_arc(ghost,14,-1.3,1.3,10,Color(c,.75-i*.19),3,true)
		Phase.FLIGHT:
			var angle := t*TAU
			canvas.draw_arc(ctx.point,23+lane*4,angle,angle+5.25,24,c,2.5,true)
			canvas.star(ctx.point+Vector2.from_angle(angle)*(23+lane*4),6,c)
		Phase.CONTACT:
			var p := ctx.point
			c.a *= 1-smoothstep(.35,1,t)
			match symbol:
				&"heart",&"prism":
					var r := (110 if symbol == &"prism" else 76)*sqrt(t)+18
					canvas.draw_arc(p,r,0,TAU,40,c,4,true)
					for i in canvas.reserve(6):
						var at := p+Vector2.from_angle(i*PI/3)*r
						canvas.star(at,8,Color(HOT,c.a) if symbol == &"heart" else c)
				&"thorns":
					for i in 12:
						var a := i*TAU/12+t
						var at := p+Vector2(cos(a),sin(a)*.56)*(95-49*t)
						canvas.draw_arc(at,9,a,a+TAU,10,c,3,true)
				&"hourglass":
					for i in 3:
						canvas.draw_line(p+Vector2(-35+i*17,21),p+Vector2(3+i*17,-21),c,2,true)
