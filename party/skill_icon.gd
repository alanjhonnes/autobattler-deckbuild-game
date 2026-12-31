extends Control

const Visual = preload("res://combat/view/skill_visual.gd")
var visual: SkillVisual = SkillVisual.new()


func _draw() -> void:
	var color := visual.tint
	draw_rect(Rect2(-20,-20,40,40),Color("0c1526"))
	draw_rect(Rect2(-20,-20,40,40),Color(color,0.54),false,1)
	_draw_symbol()


func _draw_symbol() -> void:
	var color := visual.tint
	const Art = preload("res://combat/view/vfx/insignia.gd")
	if Art.PATHS.has(visual.icon):
		Art.draw(self,visual.icon,Vector2.ZERO,16,color)
		return
	match visual.icon:
		&"drop":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-17),Vector2(10,3),Vector2(-10,3)]),color)
			draw_circle(Vector2(0,4),10,color)
			draw_arc(Vector2(0,4),6,1.8,3.1,10,Color("ffe1db"),2.5,true)
		&"fire":
			draw_colored_polygon(PackedVector2Array([Vector2(-12,6),Vector2(-10,-7),Vector2(-6,-2),Vector2(0,-17),Vector2(6,-3),Vector2(10,-8),Vector2(12,6),Vector2(7,13),Vector2(0,15),Vector2(-7,13)]),color)
			draw_colored_polygon(PackedVector2Array([Vector2(-5,9),Vector2(1,-3),Vector2(6,9),Vector2(0,14)]),Color("fff4a8"))
		&"blind":
			draw_polyline(PackedVector2Array([Vector2(-16,0),Vector2(-7,-8),Vector2(7,-8),Vector2(16,0),Vector2(7,8),Vector2(-7,8),Vector2(-16,0)]),color,3,true)
			draw_circle(Vector2.ZERO,4,color)
			draw_line(Vector2(-12,14),Vector2(12,-14),Color("0c1526"),7,true)
			draw_line(Vector2(-12,14),Vector2(12,-14),color,3.5,true)
		&"snow":
			for ray in 6:
				var axis := Vector2.UP.rotated(ray*TAU/6)
				draw_line(Vector2.ZERO,axis*17,color,3,true)
				for side in [-1,1]:
					draw_line(axis*8,axis*12+axis.orthogonal()*side*4,color,2.5,true)
		&"skull":
			draw_circle(Vector2(0,-3),13,color)
			draw_rect(Rect2(-8,4,16,10),color)
			for x in [-5,5]:
				draw_circle(Vector2(x,-2),4,Color("0c1526"))
			for x in [-3,3]:
				draw_rect(Rect2(x-1,9,2,5),Color("0c1526"))
		&"ward":
			draw_arc(Vector2.ZERO,12,0,TAU,32,color,2,true)
			draw_rect(Rect2(-2,-8,4,16),color)
			draw_rect(Rect2(-7,-4,14,4),color)
		&"barrier":
			for r in [7,13]:
				draw_arc(Vector2(0,5),r,PI,TAU,24,color,2,true)
			draw_line(Vector2(-14,8),Vector2(14,8),color,2)
		&"lance":
			draw_colored_polygon(PackedVector2Array([Vector2(-13,13),Vector2(1,-6),Vector2(13,-14),Vector2(7,-1)]),color)
			draw_line(Vector2(-13,4),Vector2(-5,-5),color,2)
		&"hex":
			draw_polyline(PackedVector2Array([Vector2(-14,0),Vector2(0,-9),Vector2(14,0),Vector2(0,9),Vector2(-14,0)]),color,2,true)
			draw_circle(Vector2.ZERO,5,color)
			draw_line(Vector2(0,-3),Vector2(0,3),Color("11142b"),2)
		&"drain":
			draw_circle(Vector2(0,5),8,color)
			draw_colored_polygon(PackedVector2Array([Vector2(-8,4),Vector2(0,-13),Vector2(8,4)]),color)
			draw_arc(Vector2(0,5),5,1.6,3,10,Color("145950"),2,true)
		&"cross":
			draw_rect(Rect2(-4,-12,8,24),color)
			draw_rect(Rect2(-12,-4,24,8),color)
		&"spiral":
			draw_circle(Vector2(0,4),8,color)
			draw_colored_polygon(PackedVector2Array([Vector2(-8,3),Vector2(0,-14),Vector2(8,3)]),color)
			draw_arc(Vector2(0,4),5,1.6,3.2,10,Color("1761a4"),2,true)
		&"shield":
			draw_polyline(PackedVector2Array([Vector2(0,-13),Vector2(11,-9),Vector2(8,6),Vector2(0,13),Vector2(-8,6),Vector2(-11,-9),Vector2(0,-13)]),color,2,true)
			draw_line(Vector2(0,-8),Vector2(0,7),color,3)
		&"sight":
			draw_arc(Vector2.ZERO,10,0,TAU,32,color,2,true)
			draw_circle(Vector2.ZERO,3,color)
			for dir in [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]:
				draw_line(dir*7,dir*15,color,2,true)
		&"seal":
			draw_arc(Vector2.ZERO,11,0,TAU,28,color,2,true)
			draw_line(Vector2(-11,11),Vector2(11,-11),color,3,true)
		&"flame":
			draw_circle(Vector2(4,4),9,color)
			for i in [-5,0,5]:
				draw_line(Vector2(-10+i,-10-i),Vector2(4,4),color,3,true)
		&"bow":
			draw_polyline(PackedVector2Array([Vector2(-12,-10),Vector2(-2,-6),Vector2(2,0),Vector2(-2,6),Vector2(-12,10)]),color,2,true)
			draw_line(Vector2(-12,-10),Vector2(-12,10),color,1,true)
			draw_line(Vector2(-13,0),Vector2(14,0),color,2,true)
			draw_polyline(PackedVector2Array([Vector2(8,-5),Vector2(14,0),Vector2(8,5)]),color,2,true)
		&"hammer":
			draw_set_transform(Vector2.ZERO,0.7)
			draw_rect(Rect2(-12,-11,24,10),color)
			draw_rect(Rect2(-2,-1,4,16),color)
		&"double":
			for x in [-9,1]:
				draw_polyline(PackedVector2Array([Vector2(x,-10),Vector2(x+9,0),Vector2(x,10)]),color,3,true)
		_:
			if visual.icon == &"sweep":
				draw_arc(Vector2.ZERO,14,-1.8,1.5,20,Color("ffb558"),3,true)
			if visual.icon == &"crescent":
				draw_arc(Vector2.ZERO,12,0.3,4.3,22,color,2,true)
			draw_set_transform(Vector2.ZERO,0.78)
			draw_colored_polygon(PackedVector2Array([Vector2(-3,6),Vector2(-3,-11),Vector2(0,-16),Vector2(3,-11),Vector2(3,6)]),color)
			draw_rect(Rect2(-9,5,18,3),color)
			draw_rect(Rect2(-1,7,2,9),color)
