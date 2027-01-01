@tool
class_name TrailEffect
extends VisualComponent

@export var plume := false
@export var width := 3.0
@export var turbulence := 14.0
@export var taper := 1.0

func valid() -> bool:
	return super.valid() and (is_finite(width) and width > 0 and is_finite(turbulence) and turbulence >= 0 and is_finite(taper)
		and taper > 0)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	if not ctx.simple: canvas.ribbon(ctx,c,plume,width,turbulence,taper)
