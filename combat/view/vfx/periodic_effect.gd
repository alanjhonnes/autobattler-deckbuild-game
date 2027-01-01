@tool
class_name PeriodicEffect
extends VisualComponent

@export var count := 3

func valid() -> bool:
	return super.valid() and (count <= 512 and count > 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	for i in canvas.reserve(count):
		var delta := Vector2(38+8*sin(i*3.9+canvas.clock),i*9-30*t)
		canvas.draw_circle(p+delta,3+i,Color(c,c.a*(1.0-smoothstep(.42,1,t))),false,1.7,true)
