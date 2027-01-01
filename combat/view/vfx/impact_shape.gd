@tool
@abstract
extends VisualComponent

## Geometry shared by the impact components. No playback state lives on a resource.
const WHITE := Color("fffbe9")
const INK := Color("180f33")

func paint(canvas, ctx: VisualEffectContext, t: float, c: Color) -> void:
	var a := c.a*(1.0-smoothstep(.28,1.0,t))
	if a < .025: return
	var center := position(ctx)
	var spread := 1.0-pow(1.0-t,4)
	var color := Color(c,a)
	var hot := Color(WHITE.lerp(c,.18),a)
	var face := -1.0 if ctx.source.x > center.x else 1.0
	draw_shape(canvas,center,face,spread,t,color,hot)

@abstract func draw_shape(canvas, p: Vector2, face: float, u: float, t: float, c: Color, hot: Color) -> void

## Split a kite along its spine so each facet catches a different light.
func shard(canvas, base: Vector2, tip: Vector2, width: float, c: Color, joint := .36) -> void:
	var delta := tip-base
	if delta.length_squared() < 1 or width < .1: return
	var ridge := base+delta*joint
	var side := delta.normalized().orthogonal()*width
	canvas.draw_colored_polygon(PackedVector2Array([base,ridge+side,tip]),c)
	canvas.draw_colored_polygon(PackedVector2Array([base,ridge-side,tip]),Color(c.lerp(WHITE,.7),c.a))
	canvas.draw_line(ridge+side,tip,Color(WHITE,c.a*.92),1.25,true)

func band(canvas, p: Vector2, radius: float, start: float, span: float, c: Color, width := 4.0) -> void:
	if absf(span) < .02: return
	var steps := maxi(5,ceili(absf(span)*radius/7))
	canvas.draw_arc(p,radius,start,start+span,steps,Color(INK,c.a*.59),width+3,true)
	canvas.draw_arc(p,radius,start,start+span,steps,c,width,true)
	canvas.draw_arc(p,radius-1,start,start+span,steps,Color(WHITE,c.a*.9),1.25,true)

func stroke(canvas, path: PackedVector2Array, c: Color, width := 5.0) -> void:
	canvas.draw_polyline(path,Color(INK,c.a*.64),width+3,true)
	canvas.draw_polyline(path,c,width,true)
	canvas.draw_polyline(path,Color(WHITE,c.a*.92),1.4,true)

func cross_light(canvas, p: Vector2, size: float, c: Color) -> void:
	for axis: Vector2 in [Vector2.UP,Vector2.RIGHT]:
		var d := size*axis
		canvas.draw_line(p-d,p+d,Color(INK,c.a*.52),size*.64)
		canvas.draw_line(p-d,p+d,c,size*.48)
		canvas.draw_line(p-d*.9,p+d*.9,Color(WHITE,c.a),size*.2)
