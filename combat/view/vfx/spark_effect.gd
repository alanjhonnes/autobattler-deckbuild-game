class_name SparkEffect
extends VisualComponent

@export var count := 8
@export var velocity := 71.0
@export var spread := TAU
@export var gravity := 24.0
@export var bonus_count := 0
@export var bonus_velocity := 0.0

func valid() -> bool:
	return super.valid() and (count <= 512 and count > 0 and is_finite(velocity) and velocity >= 0 and is_finite(spread) and spread >= 0
		and spread <= TAU and is_finite(gravity) and bonus_count <= 512 and bonus_count >= 0
		and is_finite(bonus_velocity) and bonus_velocity >= 0)

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	canvas._sparks(p,t,c,bonus_count if ctx.bonus() and bonus_count else count,bonus_velocity if ctx.bonus() and bonus_velocity else velocity,gravity,spread)
