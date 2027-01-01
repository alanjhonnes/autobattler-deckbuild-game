@tool
class_name LightEffect
extends VisualComponent

@export var radius := 207.0
@export var energy := 1.0
@export var inherit_power := true

func valid() -> bool:
	return super.valid() and is_finite(radius) and radius > 0 and is_finite(energy) and energy >= 0

func prepare(runtime, ctx: VisualEffectContext, t: float) -> void:
	var power := energy * (ctx.power if inherit_power else 1.0)
	match ctx.phase:
		VisualEffectContext.Phase.CAST:
			power *= ctx.strength * (.55 if ctx.casting else .21) * (.9+.1*sin(runtime.clock*12))
		VisualEffectContext.Phase.CONTACT:
			power *= (1.0-smoothstep(.03,.87,t)) * (1.5 if ctx.bonus() else 1.0)
	var shade := tint(ctx,t)
	runtime.offer(position(ctx)+offset,ctx.foot,shade,power*shade.a,radius*scale,priority,ctx.key)

func paint(_canvas, _ctx: VisualEffectContext, _t: float, _tint: Color) -> void:
	pass
