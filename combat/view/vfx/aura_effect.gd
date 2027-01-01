@tool
class_name AuraEffect
extends VisualComponent

enum Shape { ORBIT, CHARGES, RISING }
@export var shape := Shape.ORBIT
@export var radius := 50.0
@export var count := 3

func valid() -> bool:
	return super.valid() and (shape in Shape.values() and is_finite(radius) and radius > 0 and count <= 512 and count > 0)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.aura(ctx,p,c,shape,radius,count)
