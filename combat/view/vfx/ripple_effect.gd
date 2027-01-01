@tool
class_name RippleEffect
extends VisualComponent

@export var radius := 39.0
@export var expansion := 73.0

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and is_finite(expansion) and radius+expansion >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.ripple(ctx,p,t,c,radius,expansion)
