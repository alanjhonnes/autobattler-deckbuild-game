@tool
class_name BeamEffect
extends VisualComponent

@export var width := 4.0
@export var amplitude := 0.0

func valid() -> bool:
	return super.valid() and (is_finite(width) and width > 0 and is_finite(amplitude))

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var midpoint := (ctx.source+ctx.target)*.5 + Vector2.UP*amplitude*sin(t*TAU)
	canvas.draw_line(ctx.source,midpoint,c,width,true)
	canvas.draw_line(midpoint,ctx.target,c,width,true)
