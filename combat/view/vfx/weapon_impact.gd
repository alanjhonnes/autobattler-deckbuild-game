@tool
extends "res://combat/view/vfx/impact_shape.gd"

enum Shape { CONTACT, NEEDLE, FLANK, VERDICT, MAUL, FRACTURE, FANG, HOOK, FAN, PIERCE }
@export var shape := Shape.CONTACT

func valid() -> bool:
	return super.valid() and shape in Shape.values()

func draw_shape(canvas, p: Vector2, face: float, u: float, t: float, c: Color, hot: Color) -> void:
	var forward := Vector2(face,0)
	match shape:
		Shape.CONTACT:
			canvas.star(p,17*(1-t),hot,1.4)
			shard(canvas,p-forward*33,p+forward*(19+30*u),4,c)
		Shape.NEEDLE:
			var axis := Vector2(face,-.15)
			var tip := p+axis*(24+104*u)
			shard(canvas,p-axis*(118-100*t),tip,7*(1-t),c,.61)
			canvas.star(tip,9,hot,1.65)
			shard(canvas,p-axis*78+Vector2.DOWN*14,p+axis*65+Vector2.DOWN*14,2,c)
		Shape.FLANK:
			for side: float in [-1,1]:
				var axis := Vector2(face,side*.52)
				shard(canvas,p-axis*(125-64*u),p+axis*(9+36*u),11,c,.7)
			canvas.star(p,22*(1-t),hot)
		Shape.VERDICT:
			for side: float in [-1,1]:
				var axis := Vector2(side,.93)
				shard(canvas,p-axis*(108-36*u),p+axis*(18+65*u),16,c,.48)
				shard(canvas,p-axis*42-Vector2(side*18,0),p+axis*37-Vector2(side*18,0),3,c)
			canvas.star(p,30*(1-t),hot,1.7)
		Shape.MAUL:
			var center := p+forward*16*u
			for i in 3:
				var r := 18+u*(25+i*24)
				band(canvas,center,r,-1.28 if face>0 else PI-1.28,2.56,c,10-i*3)
			shard(canvas,p-forward*95,center+forward*30,17,c,.8)
			canvas.star(center,25,hot,1.35)
		Shape.FRACTURE:
			var origin := p+Vector2.DOWN*(20+52*u)
			shard(canvas,p+Vector2.UP*108,origin,15,c,.8)
			canvas._ring(origin,28+106*u,c,5*(1-t),.25)
			for i in 7:
				var axis := Vector2.from_angle(i*TAU/7+.23)
				var across := axis.orthogonal()
				var d := Vector2(1,.45)*(30+96*u)
				stroke(canvas,PackedVector2Array([origin,origin+d*(axis*.39+across*.1),origin+d*(axis*.6-across*.05),origin+d*axis]),c,4)
			canvas.star(origin,43*(1-t),hot,.5)
		Shape.FANG:
			for side: float in [-1,1]:
				var jaw := p+Vector2(0,side*(95-60*u))
				canvas._slash(jaw,0,62,-side*21,7,c,c.a)
				for x: float in [-39,-13,13,39]:
					var at := jaw+Vector2(x,-side*7)
					shard(canvas,at,at+Vector2(-.18*x,-side*(43 if absf(x)>30 else 24)),10,c,.16)
		Shape.HOOK:
			for i in 3:
				var at := p+Vector2(face*(i-1)*25,(1-i)*8)
				canvas.blade(at,1.06,face,75-i*5,42,7,c,t,.47,.2)
		Shape.FAN:
			for i in 2:
				var r := 99+48*u-i*20
				var y := 12+30*u-i*16
				canvas.blade(p+Vector2(0,y),.03,face,r,46,13-i*7,c,t,.5,0)
		Shape.PIERCE:
			var tip := p+forward*(13+42*u)
			shard(canvas,p-forward*61,tip,5,c,.76)
			for side: float in [-1,1]:
				shard(canvas,tip-forward*26+Vector2(0,side*17),tip,4,c)
