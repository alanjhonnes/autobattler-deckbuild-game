class_name SlashEffect
extends VisualComponent

@export var angle := -.78
@export var length := 1.0
@export var bend := 12.0
@export var width := 5.0
@export var count := 1
@export var spacing := Vector2(14,0)
@export var fixed_length := false
@export var mirror := true

func valid() -> bool:
	return super.valid() and (is_finite(angle) and is_finite(length) and length > 0 and is_finite(bend) and is_finite(width) and width > 0
		and count <= 512 and count > 0 and spacing.is_finite())

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var p := position(ctx)
	var a := c.a*(1.0-smoothstep(.09,.74,t))
	var dir := -1.0 if mirror and ctx.event and ctx.event.actor_id >= ctx.event.target_id else 1.0
	var r := 1.0 if fixed_length else (38.0+25*smoothstep(0,.27,t))*(1.38 if ctx.bonus() else 1.0)
	for i in count:
		canvas._slash(p+spacing*(i-(count-1)*.5),angle*dir,r*length,bend,width,c,a)
