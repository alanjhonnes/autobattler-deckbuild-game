@tool
@abstract
extends VisualComponent

const Art = preload("res://combat/view/vfx/insignia.gd")
const Phase = VisualEffectContext.Phase
const INK := Color("111427")
const HOT := Color("fff8d9")
@export var symbol: StringName

func valid() -> bool:
	return super.valid() and Art.PATHS.has(symbol)

func emblem(canvas, p: Vector2, r: float, c: Color, engraved := false) -> void:
	canvas.glow(p,r*2.2,c,c.a*.52)
	canvas.draw_circle(p,r,Color(INK,c.a*.94))
	canvas.draw_arc(p,r,0,TAU,32,c,2,true)
	if engraved:
		canvas.draw_arc(p,r*.84,0,TAU,32,Color(HOT,c.a*.68),1,true)
		for i in 12:
			var d := Vector2.from_angle(i*TAU/12)
			canvas.draw_line(p+d*r*.86,p+d*r,Color(HOT,c.a),2)
	Art.draw(canvas,symbol,p,r*.73,c)

func motes(canvas, a: Vector2, b: Vector2, t: float, c: Color, count := 4) -> void:
	for i in canvas.reserve(count):
		var u := clampf(t*1.5-i*.45/count,0,1)
		var p := a.lerp(b,u)+Vector2(10*sin(i*5.1),-32-i*6)*sin(PI*u)
		canvas.glow(p,16,c,c.a*.8)
		canvas.star(p,5,c)
