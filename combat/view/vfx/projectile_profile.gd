@tool
class_name ProjectileProfile
extends VisualPhase

enum Path { STRAIGHT, PARABOLA, HEIGHT_ADJUSTED, CURVE, BEAM }
@export var trajectory := Path.PARABOLA
@export var height := 22.0
@export var far_height := 100.0
@export var elevation: Curve
@export_range(0.01,1.0) var flight_fraction := 0.64
@export_range(2,64) var samples := 11
@export_range(0.001,1.0) var sample_step := 0.024

func valid() -> bool:
	return super.valid() and trajectory in Path.values() and samples >= 2 and samples <= 64 and (
		flight_fraction > 0 and flight_fraction <= 1 and sample_step > 0 and sample_step <= 1
		and is_finite(height) and is_finite(far_height) and (trajectory != Path.CURVE or elevation != null))

func flight_ticks(activation: int) -> int:
	if trajectory == Path.BEAM: return activation
	return mini(BattleState.ticks(seconds), maxi(1,roundi(activation * flight_fraction)))

func trace(ctx: VisualEffectContext, progress: float, detailed: bool) -> void:
	var arc := height
	if trajectory == Path.HEIGHT_ADJUSTED:
		arc = lerpf(height,far_height,clampf((ctx.foot.y-375.)/90.,0.,1.))
	elif trajectory in [Path.STRAIGHT,Path.BEAM]: arc = 0.0
	var count := samples if detailed else 2
	for i in count:
		var t := maxf(0,progress-i*sample_step)
		var at := ctx.tip.lerp(ctx.target,t)
		at.y -= arc * (elevation.sample_baked(t) if trajectory == Path.CURVE else 4*t*(1-t))
		ctx.trail[i] = at
	ctx.point = ctx.trail[0]
