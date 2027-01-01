@tool
class_name FlashEffect
extends VisualComponent

@export var intensity := .26
@export var radius := 47.0

func valid() -> bool:
	return super.valid() and (is_finite(intensity) and intensity >= 0 and is_finite(radius) and radius > 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.glow(p,radius,c,c.a*intensity*(1.0-t))
	canvas.star(p,radius*.35*(1-t),c)
