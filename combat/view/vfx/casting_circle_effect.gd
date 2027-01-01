@tool
class_name CastingCircleEffect
extends VisualComponent

enum Shape { CASTER, ALLIES, TARGETS }
@export var shape := Shape.CASTER
@export var radius := 57.0

func valid() -> bool:
	return super.valid() and (shape in Shape.values() and is_finite(radius) and radius > 0)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	if not ctx.warning: canvas.circle_charge(ctx,c,shape,radius)
