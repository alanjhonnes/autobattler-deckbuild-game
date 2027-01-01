@tool
class_name StarEffect
extends VisualComponent

@export var size := 13.0
@export var aspect := 1.45
@export var bonus_size := 26.0

func valid() -> bool:
	return super.valid() and (is_finite(size) and size > 0 and is_finite(aspect) and aspect > 0 and is_finite(bonus_size)
		and bonus_size >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.star(p,bonus_size if ctx.bonus() else size,Color(c,c.a*(1-smoothstep(.09,.74,t))),aspect)
