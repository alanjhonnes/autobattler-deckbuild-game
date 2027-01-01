@tool
extends "res://combat/view/vfx/impact_shape.gd"

enum Shape { BLOOM, MANE, PULSE, CLEANSE, HELIX, RETURN, RENEW }
@export var shape := Shape.BLOOM

func valid() -> bool:
	return super.valid() and shape in Shape.values()

func draw_shape(canvas, p: Vector2, face: float, u: float, t: float, c: Color, hot: Color) -> void:
	match shape:
		Shape.BLOOM:
			var center := p+Vector2(0,29-61*u)
			cross_light(canvas,center,23,c)
			for i in 6:
				var dir := Vector2.from_angle(i*PI/3+t*.49)
				var at := center+dir*(21+39*u)
				canvas.star(at,6+4*sin(i*3+t*PI),hot,1.4)
				canvas.glow(at,20,c,c.a*.65)
		Shape.MANE:
			for i in 13:
				var dir := Vector2.from_angle(-PI*.5+i*TAU/13)
				var base := p+dir*28
				var tip := p+dir*(54+u*(25+18*(i%2)))+Vector2.DOWN*12
				shard(canvas,base,tip,13,c,.32)
			for side: float in [-1,1]:
				shard(canvas,p+Vector2(side*28,-15),p+Vector2(side*6,0),6,hot)
			shard(canvas,p,p+Vector2.DOWN*33,11,c)
		Shape.PULSE:
			var base := p+Vector2.DOWN*55
			for i in 2:
				var r := 27+82*u-i*18
				canvas._ring(base-Vector2.DOWN*i*19,r,c,4-i,.29)
			for i in 2:
				var top := p+Vector2(0,14+i*27-71*u)
				for side: float in [-1,1]:
					shard(canvas,top+Vector2(side*43,24),top,7,c)
		Shape.CLEANSE:
			for i in 4:
				var angle := i*PI*.5-u*.68
				var at := p+Vector2.from_angle(angle+.6)*43*u-Vector2.DOWN*24*u
				band(canvas,at,37,angle,1.38-u*.61,c,5)
				canvas.star(at+Vector2.from_angle(angle)*37,10,hot,1.52)
			canvas.star(p,32*(1-t),hot,1.52)
		Shape.HELIX:
			for i in 2:
				var path := PackedVector2Array()
				for j in 25:
					var f := j/24.0
					var x := cos(PI*i+u*4+f*TAU*1.3)*41
					path.append(p+Vector2(x,(.5-f)*(63+83*u)))
				stroke(canvas,path,c,4)
				canvas.star(path[24],12,hot)
			cross_light(canvas,p,13,c)
		Shape.RETURN:
			for side: float in [-1,1]:
				var at := p+Vector2(side*(80-58*u),17-37*u)
				shard(canvas,at+Vector2(side*24,-24),at+Vector2(-side*13,24),10,c)
			cross_light(canvas,p+Vector2(0,24-34*u),16,c)
		Shape.RENEW:
			for i in 3:
				var dir := Vector2.from_angle(i*TAU/3+t*4)
				var at := p+dir*(38-25*u)
				canvas.star(at,10,hot,1.6)
			canvas._ring(p,18+19*u,c,2,.83)
