@tool
extends "res://combat/view/vfx/impact_shape.gd"

enum Shape { NOVA, FLARE, DART, LOCK, BREAK, SEAL, ECLIPSE, TORCH, LANCE, ICE, CURSE, SIPHON, ORB }
@export var shape := Shape.NOVA

func valid() -> bool:
	return super.valid() and shape in Shape.values()

func draw_shape(canvas, p: Vector2, face: float, u: float, t: float, c: Color, hot: Color) -> void:
	var forward := Vector2(face,0)
	match shape:
		Shape.NOVA:
			# Stagger the fletching without adding extra contact flashes.
			for i in 7:
				var axis := Vector2.from_angle(-2.9+i*.43)
				var tip := p+axis*(34+u*(49+19*(i%2)))
				shard(canvas,p+axis*12,tip,7,c,.78)
				for side: float in [-1,1]:
					shard(canvas,tip-axis*23,tip+axis.orthogonal()*side*9,3,c)
			canvas.star(p,43*(1-t),hot,.82)
		Shape.FLARE:
			for i in 8:
				var axis := Vector2.from_angle(i*PI/4+t*.21)
				var r := 34+u*(37 if i%2 else 82)
				shard(canvas,p, p+axis*r,9,c,.27)
			canvas.star(p,55*(1-t),hot,1.25)
			canvas._ring(p,34+64*u,c,3,.24)
		Shape.DART:
			shard(canvas,p-forward*53,p+forward*38,6,c,.64)
			for i in 5:
				var dir := Vector2.from_angle(i*.54-1.08)*Vector2(face,1)
				var bead := p+dir*(22+u*(39+i%2*19))+Vector2.DOWN*44*t*t
				shard(canvas,bead-dir*19,bead,5,c,.75)
				canvas.draw_circle(bead,4,hot)
		Shape.LOCK:
			for i in 4:
				var axis := Vector2.from_angle(PI*.5*i)
				var corner := p+(axis+axis.orthogonal())*(82-43*u)
				stroke(canvas,PackedVector2Array([corner-axis*28,corner,corner-axis.orthogonal()*28]),c,6)
				shard(canvas,p+axis*(96-42*u),p+axis*27,6,c)
			canvas.draw_circle(p,6,hot)
		Shape.BREAK:
			for i in 5:
				var angle := TAU*i/5+t*.5
				var axis := Vector2.from_angle(angle)
				var center := p+axis*45*u
				band(canvas,center,34,angle-.52,.98,c,9)
				shard(canvas,center+axis*31,center+axis*61,7,c)
			shard(canvas,p-Vector2(face,-.78)*75,p+Vector2(face,-.78)*89,6,hot)
		Shape.SEAL:
			var radius := 82-36*u
			canvas.draw_circle(p,radius,Color(INK,c.a*.64))
			band(canvas,p,radius,0,TAU,c,5)
			for i in 5:
				var x := (i-2)*13
				var h := (38-absf(x)*.77)*(1-u)+4
				canvas.draw_line(p+Vector2(x,-h),p+Vector2(x,h),hot,5)
			shard(canvas,p+Vector2(-53,53),p+Vector2(53,-53),6,c)
		Shape.ECLIPSE:
			var r := 28+52*u
			canvas.draw_circle(p,r,Color(INK,c.a*.87))
			band(canvas,p,r,t*PI,TAU,c,8)
			for i in 8:
				var axis := Vector2.from_angle(i*PI/4+u*.46)
				shard(canvas,p+axis*r,p+axis*(r+19+22*(i%2)),8,c)
			canvas.draw_circle(p,r*.66,hot)
			canvas.draw_circle(p+Vector2(.28,-.12)*r,r*.63,Color(INK,c.a))
		Shape.TORCH:
			for i in 5:
				var x := (i-2)*21.0
				var base := p+Vector2(x,55-26*t)
				var tip := base+Vector2(sin(i*3+t*7)*21,-(42+125*u)*(1-.009*absf(x)))
				# Monotone height keeps the twisting flame edges from crossing.
				var flame := PackedVector2Array()
				flame.resize(20)
				for j in 11:
					var f := j*.1
					var at := base.lerp(tip,f)+Vector2(15*sin(f*6+i+t*9)*f,0)
					var width := Vector2(23*sin(PI*f)*(1.35-f),0)
					flame[j] = at+width
					if j > 0 and j < 10: flame[20-j] = at-width
				canvas.draw_colored_polygon(flame,Color(c,c.a*.86))
				shard(canvas,base,base.lerp(tip,.69),11,Color(canvas.GOLD,c.a))
			canvas.star(p+Vector2(0,28-32*u),19,hot,2)
		Shape.LANCE:
			var tip := p+forward*(40+115*u)
			shard(canvas,p-forward*(129-63*t),tip,15,c,.6)
			for i in 3:
				var at := p+forward*(85*u-63+i*34)
				canvas.draw_arc(at,28-i*4,-PI*.5,PI*.5,18,hot,3,true)
				canvas.draw_arc(at,28-i*4,PI*.5,PI*1.5,18,c,5,true)
		Shape.ICE:
			for i in 6:
				var axis := Vector2.from_angle(TAU*i/6-PI*.5)
				var r := 33+62*u
				shard(canvas,p, p+axis*r,10,c,.59)
				for side: float in [-1,1]:
					shard(canvas,p+axis*r*.43,p+axis*r*.68+axis.orthogonal()*side*18,4,c)
			canvas.star(p,21,hot)
		Shape.CURSE:
			for i in 3:
				var path := PackedVector2Array()
				for j in 17:
					var f := j/16.0
					var dir := Vector2.from_angle(i*TAU/3+f*2.8+t*3)
					path.append(p+dir*(1.0-f)*(102-41*u))
				stroke(canvas,path,c,5)
				shard(canvas,path[2],path[0],7,c)
			canvas.draw_circle(p,18,Color(INK,c.a))
			shard(canvas,p+Vector2.UP*14,p+Vector2.DOWN*14,6,c)
		Shape.SIPHON:
			for i in 3:
				var angle := i*TAU/3+t*4
				band(canvas,p,72-49*u,angle,1.55,c,7)
				canvas.star(p+Vector2.from_angle(angle)*(72-49*u),9,hot)
			canvas.star(p,22*(1-t),hot,1.7)
		Shape.ORB:
			band(canvas,p,12+22*u,0,TAU,c,3)
			canvas.star(p,21*(1-t),hot,1.4)
