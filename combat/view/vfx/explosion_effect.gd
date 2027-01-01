@tool
class_name ExplosionEffect
extends VisualComponent

@export var radius := 76.0
@export var count := 11
@export var eclipse := false
@export var flame_front := false

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and count <= 512 and count >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	if flame_front:
		canvas.fire_burst(p,t,c,radius,ctx.initial_impacts)
	else:
		canvas._nova(p,t,c,eclipse,radius,count)
