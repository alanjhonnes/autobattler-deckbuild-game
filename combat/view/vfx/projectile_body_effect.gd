@tool
class_name ProjectileBodyEffect
extends VisualComponent

enum Shape { ARROW, FIRE, SEAL, STAR }
@export var shape := Shape.ARROW
@export var radius := 3.0

func valid() -> bool:
	return super.valid() and (shape in Shape.values() and is_finite(radius) and radius > 0)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.body(ctx,p,c,shape,radius)
