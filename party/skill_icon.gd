extends Control

const COLORS := {
	&"venom_dart": Color("9ae992"), &"fireball": Color("ff9364"),
	&"rally": Color("f9dd86"), &"silence": Color("ce91ff"),
	&"heal": Color("79edaa"), &"purify": Color("73dcff"), &"aegis": Color("f6dc85"),
	&"execute": Color("ffac73"), &"mark": Color("7aeac9"),
	&"interrupt": Color("85beff"), &"keen_strike": Color("dea6ff"),
	&"quick_strike": Color("ffe194"), &"heavy_blow": Color("fe8584")
}
var id: StringName


func _draw() -> void:
	var color: Color = COLORS.get(id,Color.WHITE)
	draw_rect(Rect2(-20,-20,40,40),Color("0c1526"))
	draw_rect(Rect2(-20,-20,40,40),Color(color,0.54),false,1)
	match id:
		&"heal", &"rally":
			draw_rect(Rect2(-4,-12,8,24),color)
			draw_rect(Rect2(-12,-4,24,8),color)
		&"purify":
			draw_circle(Vector2(0,4),8,color)
			draw_colored_polygon(PackedVector2Array([Vector2(-8,3),Vector2(0,-14),Vector2(8,3)]),color)
			draw_arc(Vector2(0,4),5,1.6,3.2,10,Color("1761a4"),2,true)
		&"aegis", &"brace":
			draw_polyline(PackedVector2Array([Vector2(0,-13),Vector2(11,-9),Vector2(8,6),Vector2(0,13),Vector2(-8,6),Vector2(-11,-9),Vector2(0,-13)]),color,2,true)
			draw_line(Vector2(0,-8),Vector2(0,7),color,3)
		&"mark":
			draw_arc(Vector2.ZERO,10,0,TAU,32,color,2,true)
			draw_circle(Vector2.ZERO,3,color)
			for dir in [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]:
				draw_line(dir*7,dir*15,color,2,true)
		&"silence":
			draw_arc(Vector2.ZERO,11,0,TAU,28,color,2,true)
			draw_line(Vector2(-11,11),Vector2(11,-11),color,3,true)
		&"fireball":
			draw_circle(Vector2(4,4),9,color)
			for i in [-5,0,5]:
				draw_line(Vector2(-10+i,-10-i),Vector2(4,4),color,3,true)
		&"interrupt", &"venom_dart":
			draw_polyline(PackedVector2Array([Vector2(-12,-10),Vector2(-2,-6),Vector2(2,0),Vector2(-2,6),Vector2(-12,10)]),color,2,true)
			draw_line(Vector2(-12,-10),Vector2(-12,10),color,1,true)
			draw_line(Vector2(-13,0),Vector2(14,0),color,2,true)
			draw_polyline(PackedVector2Array([Vector2(8,-5),Vector2(14,0),Vector2(8,5)]),color,2,true)
		&"heavy_blow":
			draw_set_transform(Vector2.ZERO,0.7)
			draw_rect(Rect2(-12,-11,24,10),color)
			draw_rect(Rect2(-2,-1,4,16),color)
		&"quick_strike":
			for x in [-9,1]:
				draw_polyline(PackedVector2Array([Vector2(x,-10),Vector2(x+9,0),Vector2(x,10)]),color,3,true)
		_:
			if id == &"sweep":
				draw_arc(Vector2.ZERO,14,-1.8,1.5,20,Color("ffb558"),3,true)
			if id == &"keen_strike":
				draw_arc(Vector2.ZERO,12,0.3,4.3,22,color,2,true)
			draw_set_transform(Vector2.ZERO,0.78)
			draw_colored_polygon(PackedVector2Array([Vector2(-3,6),Vector2(-3,-11),Vector2(0,-16),Vector2(3,-11),Vector2(3,6)]),color)
			draw_rect(Rect2(-9,5,18,3),color)
			draw_rect(Rect2(-1,7,2,9),color)
