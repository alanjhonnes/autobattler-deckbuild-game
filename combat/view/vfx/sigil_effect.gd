@tool
class_name SigilEffect
extends VisualComponent

@export var radius := 66.0
@export var speed := 1.5
@export var squash := .25
@export var rays := 12

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 7 and is_finite(speed) and is_finite(squash) and squash > 0 and rays >= 1
		and rays <= 128)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._sigil(p,radius,c,c.a*ctx.strength,canvas.clock*speed,squash,rays)
