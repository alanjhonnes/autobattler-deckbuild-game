@tool
@abstract
class_name VisualComponent
extends Resource

## A component is shared authoring data. Playback state belongs to its context.
enum Layer { GROUND, FOREGROUND }
enum Anchor { DEFAULT, FEET, SOURCE, TARGET, WEAPON, ORIGINAL_TARGET }
enum Priority { DECORATIVE, NORMAL, HIGH, CRITICAL }
@export var key: StringName
@export var layer := Layer.FOREGROUND
@export var anchor := Anchor.DEFAULT
@export var priority := Priority.NORMAL
@export var delay := 0.0
## Zero stretches the component across its parent phase.
@export var duration := 0.0
@export var offset := Vector2.ZERO
@export var scale := 1.0
@export var rotation := 0.0
@export var color := Color.WHITE
@export_range(0,1) var opacity := 1.0
@export var curve: Curve
@export var gradient: Gradient

func valid() -> bool:
	if not Vector4(color.r,color.g,color.b,color.a).is_finite(): return false
	return layer in Layer.values() and priority in Priority.values() and anchor in Anchor.values() and (
		is_finite(delay) and delay >= 0 and is_finite(duration) and duration >= 0 and offset.is_finite()
		and is_finite(scale) and scale > 0 and is_finite(rotation) and opacity >= 0 and opacity <= 1)

func progress(ctx: VisualEffectContext) -> float:
	var elapsed := ctx.elapsed - BattleState.ticks(delay)
	if elapsed < 0: return -1
	var ticks := BattleState.ticks(duration) if duration else ctx.duration
	var t := elapsed/maxi(1,ticks)
	if ctx.looping: t = fposmod(t,1.0)
	elif t >= 1.0: return -1
	return clampf(curve.sample_baked(t),0.0,1.0) if curve else t

func tint(ctx: VisualEffectContext, t: float) -> Color:
	var result := ctx.tint * color
	if gradient: result *= gradient.sample(t)
	result.a *= opacity
	return result

func position(ctx: VisualEffectContext) -> Vector2:
	match anchor:
		Anchor.FEET: return ctx.foot
		Anchor.SOURCE: return ctx.source
		Anchor.TARGET: return ctx.target
		Anchor.WEAPON: return ctx.tip
		Anchor.ORIGINAL_TARGET: return ctx.original
	return ctx.point

func prepare(_runtime, _ctx: VisualEffectContext, _t: float) -> void:
	pass

@abstract func paint(canvas, ctx: VisualEffectContext, t: float, tint_color: Color) -> void
