@tool
class_name ChargeEffect
extends VisualComponent

enum Shape { STANDARD, SMALL, MAGIC, FLAME, ECLIPSE }
@export var shape := Shape.STANDARD
@export var count := 5

func valid() -> bool:
	return super.valid() and (shape in Shape.values() and count <= 512 and count >= 0)

func paint(canvas, ctx: VisualEffectContext, _t: float, c: Color) -> void:
	var p := position(ctx)
	canvas.charge(ctx,p,c,shape,count)
