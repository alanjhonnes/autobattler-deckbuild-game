@tool
class_name RingEffect
extends VisualComponent

@export var radius := 39.0
@export var expansion := 73.0
@export var width := 2.6
@export var squash := .25

func valid() -> bool:
	return super.valid() and (is_finite(radius) and radius > 0 and is_finite(expansion) and radius+expansion >= 0 and is_finite(width)
		and width > 0 and is_finite(squash) and squash > 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._ring(p,radius+expansion*(1-(1-t)*(1-t)),Color(c,c.a*(1-t)),width,squash)
