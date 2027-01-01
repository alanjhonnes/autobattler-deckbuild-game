@tool
extends "res://combat/view/vfx/impact_shape.gd"

enum Shape { PLATES, FACETS, SUN, GUARD, WINGS, BANDS, FURY, FOCUS, AIM, HASTE }
@export var shape := Shape.PLATES

func valid() -> bool:
	return super.valid() and shape in Shape.values()

func draw_shape(canvas, p: Vector2, face: float, u: float, t: float, c: Color, hot: Color) -> void:
	match shape:
		Shape.PLATES:
			for side: float in [-1,1]:
				var origin := p+Vector2(side*(52-49*u),0)
				var path := PackedVector2Array([origin+Vector2(0,-65),origin+Vector2(side*61,-42),origin+Vector2(side*48,27),origin+Vector2(0,73)])
				canvas.draw_colored_polygon(path,Color(c,c.a*.38))
				stroke(canvas,path,c,7)
				shard(canvas,origin+Vector2(side*40,-34),origin+Vector2(0,42),9,c)
			canvas.star(p,16,hot,1.75)
		Shape.FACETS:
			for i in 6:
				var dir := Vector2.from_angle(PI*i/3+t*.22)
				var center := p+dir*(86-40*u)
				var hex := PackedVector2Array()
				for j in 6:
					hex.append(center+Vector2.from_angle(PI*(j+.5)/3+t*.22)*25)
				canvas.draw_colored_polygon(hex,Color(c,c.a*(.15+i*.06)))
				hex.append(hex[0])
				stroke(canvas,hex,c,3)
			canvas.star(p,16,hot,1.3)
		Shape.SUN:
			var r := 26+31*u
			band(canvas,p,r,0,TAU,c,4)
			for i in 12:
				var dir := Vector2.from_angle(PI*i/6+.3*u)
				shard(canvas,p+dir*r,p+dir*(r+13+15*(i%2)),6,c)
			cross_light(canvas,p,31,c)
		Shape.GUARD:
			var foot := p+Vector2.DOWN*(24+30*u)
			canvas._ring(foot,77,c,5,.31)
			for i in 5:
				var x := (i-2)*29.0
				var base := foot+Vector2(x,18-absf(x)*.25)
				var top := base+Vector2(0,-(84-absf(x)*.55)*(.54+.46*u))
				shard(canvas,base,top,13,c,.68)
				canvas.draw_line(base,base+Vector2.UP*19,hot,4)
		Shape.WINGS:
			for side: float in [-1,1]:
				for i in 5:
					var root := p+Vector2(side*12,i*11-26)
					var tip := root+Vector2(side*(124-14*i)*(1-.35*u),-65+16*i+35*u)
					shard(canvas,root,tip,13-i,c,.35)
			canvas._ring(p+Vector2(0,-78+19*u),31,hot,4,.33)
			canvas.star(p,20,hot,1.9)
		Shape.BANDS:
			for i in 3:
				var at := p+Vector2(0,(i-1)*(63-35*u))
				canvas._ring(at,72-12*u,Color(INK,c.a*.86),11,.29)
				canvas._ring(at,72-12*u,c,7,.29)
				for x: float in [-34,0,34]:
					canvas.draw_circle(at+Vector2(x,18-absf(x)*.1),3,hot)
			shard(canvas,p+Vector2.UP*61,p+Vector2.DOWN*66,12,c)
		Shape.FURY:
			for i in 9:
				var dir := Vector2.from_angle(-PI+i*PI/8)
				var root := p+Vector2.DOWN*45+dir*21
				var tip := root+dir*(40+u*(39+41*(i%2)))
				shard(canvas,root,tip,12,c,.33)
			for side: float in [-1,1]:
				shard(canvas,p+Vector2(side*46,-25),p+Vector2(0,12),11,hot)
		Shape.FOCUS:
			var radius := 92-55*u
			for side: float in [-1,1]:
				canvas._slash(p+Vector2(0,side*radius*.52),0,radius*1.37,-side*radius*.52,8,c,c.a)
			canvas.draw_circle(p,radius*.48,Color(INK,c.a))
			shard(canvas,p+Vector2.UP*radius*.48,p+Vector2.DOWN*radius*.48,7,c)
		Shape.AIM:
			for i in 3:
				var origin := p+Vector2(face*(i*39-78+42*u),0)
				for side: float in [-1,1]:
					shard(canvas,origin+Vector2(-face*25,side*(54-20*u)),origin+Vector2(face*17,0),8,c)
			shard(canvas,p-Vector2(face*85,0),p+Vector2(face*97,0),3,c)
		Shape.HASTE:
			var r := 43+23*u
			for i in 12:
				var axis := Vector2.from_angle(i*PI/6+u*1.7)
				shard(canvas,p+axis*r,p+axis*(r+(21 if i%3==0 else 10)),5,c)
			for i in 2:
				var angle := i*PI+u*4
				band(canvas,p,r-5,angle,2.37,c)
				shard(canvas,p,p+Vector2.from_angle(angle+i*.74)*(r-12),5,c)
