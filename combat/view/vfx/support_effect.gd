@tool
class_name SupportEffect
extends VisualComponent

enum Shape { BLOOM, SPIRAL, SUNRISE, WARD }
@export var shape := Shape.BLOOM
@export var count := 12

func valid() -> bool:
	return super.valid() and (shape in Shape.values() and count <= 512 and count >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._support(p,t,c,shape,canvas.clock,count)
