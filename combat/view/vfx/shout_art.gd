@tool
extends "res://combat/view/vfx/emblem_component.gd"

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := ctx.point
	if ctx.phase == Phase.PERSISTENT:
		Art.draw(canvas,symbol,p+Vector2(0,46),13,Color(c,.6+.16*sin(TAU*t)))
		return
	var u := 1.0-pow(1.0-t,3)
	c.a *= 1.0-smoothstep(.35,1,t)
	if ctx.event and ctx.event.kind == BattleEvent.HIT:
		canvas.star(p,34*(1-t),c,.45)
		canvas.star(p,18*(1-t),Color(HOT,c.a),1.6)
		return
	if ctx.event and ctx.event.kind == BattleEvent.CLEANSE:
		for i in 8:
			var d := Vector2.from_angle(i*PI/4)
			var center := p+d*(29+50*u)+Vector2.DOWN*t*t*48
			canvas.draw_arc(center,9,i+t,i+t+4.7,9,Color(INK,c.a),6,true)
			canvas.draw_arc(center,9,i+t,i+t+4.7,9,Color("c89cff",c.a),2,true)
		return
	if ctx.event and ctx.event.actor_id == ctx.event.target_id:
		for i in 2:
			canvas.draw_arc(p,29+u*(113-i*28),0,TAU,48,Color(c,c.a*(1-t)*.76),3,true)
	var center := p+Vector2.UP*(16*u)
	canvas.glow(center,67,c,c.a*.7)
	if symbol == &"rampart":
		for side in [-1,1]:
			Art.draw(canvas,symbol,center+Vector2(side*(68-39*u),8),20,Color(c,c.a*.68))
	Art.draw(canvas,symbol,center,30,c)
