class_name ExplosionEffect
extends VisualComponent

@export var radius := 76.0
@export var count := 11
@export var eclipse := false

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and count <= 512 and count >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._nova(p,t,c,eclipse,radius,count)
