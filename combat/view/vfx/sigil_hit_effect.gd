@tool
class_name SigilHitEffect
extends VisualComponent

enum Shape { SIGHT, SEAL, SHATTER, BARRIER }
@export var shape := Shape.SIGHT

func valid() -> bool:
	return super.valid() and (shape in Shape.values())

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._sigil_hit(p,t,c,shape)
