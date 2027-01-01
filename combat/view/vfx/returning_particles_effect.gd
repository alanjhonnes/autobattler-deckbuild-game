@tool
class_name ReturningParticlesEffect
extends VisualComponent

@export var count := 14
@export var curvature := 45.0
@export var stagger := .047
@export var reverse := false

func valid() -> bool:
	return super.valid() and (count <= 512 and count > 0 and is_finite(curvature) and is_finite(stagger) and stagger >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	var end := ctx.source
	for i in canvas.reserve(count):
		var u := clampf(t*1.65-i*stagger,0,1)
		if reverse: u = 1.0-u
		var at := p.lerp(end,u)+Vector2(0,sin(u*PI)*(sin(i*2.4+u*TAU)*19-curvature))
		canvas.glow(at,16,c,c.a*.65*sin(PI*u))
		canvas.star(at,4,Color(canvas.PEARL,c.a*sin(PI*u)),1.2)
