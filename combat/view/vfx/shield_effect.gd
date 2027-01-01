@tool
class_name ShieldEffect
extends VisualComponent

@export var radius := 34.0
@export var expansion := 12.0

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and is_finite(expansion) and radius+expansion >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._shield(p,radius+expansion*sin(t*PI),c,c.a*(1.0-smoothstep(.37,1,t)))
