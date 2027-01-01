@tool
class_name GlowEffect
extends VisualComponent

@export var radius := 70.0
@export var height := 1.0
@export var falloff := 1.0

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and is_finite(height) and height > 0 and is_finite(falloff) and falloff >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.glow(p,radius,c,c.a*pow(1-t,falloff),height)
