extends Control

## Shared line art for the atlas markers, legend and Expedition controls.
var symbol := ""
var tint := Color.WHITE

func _init(key := "", ink := Color.WHITE, extent := 24.0) -> void:
	symbol = key
	tint = ink
	custom_minimum_size = Vector2.ONE * extent
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER
	size_flags_horizontal = SIZE_SHRINK_CENTER

func _draw() -> void:
	paint(self, symbol, size * 0.5, minf(size.x,size.y), tint)

static func _stroke(canvas: CanvasItem, coords: Array, ink: Color, weight := 1.9) -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	canvas.draw_polyline(points,ink,weight,true)

static func paint(canvas: CanvasItem, key: String, center: Vector2, extent: float, ink: Color) -> void:
	canvas.draw_set_transform(center,0,Vector2.ONE * (extent/24.0))
	match key:
		"Compass":
			canvas.draw_arc(Vector2.ZERO,9,0,TAU,48,ink,0.9,true)
			canvas.draw_arc(Vector2.ZERO,7.3,0,TAU,48,Color(ink,0.45),0.55,true)
			for i in 4:
				canvas.draw_set_transform(center,i*PI/2,Vector2.ONE * (extent/24.0))
				_stroke(canvas,[0,-12,2,-2,0,0,-2,-2,0,-12],ink,0.65)
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(-2,-2),Vector2.ZERO]),ink)
				_stroke(canvas,[3,-3,7,-7],ink,0.75)
		"Battle":
			for dir in [-1,1]:
				canvas.draw_set_transform(center,0,Vector2(dir,1)*(extent/24.0))
				_stroke(canvas,[-6,6,7,-8,10,-9,9,-6,-5,7],ink,1.55)
				_stroke(canvas,[-9,3,-3,9],ink,2.2)
				_stroke(canvas,[-6,6,-10,10],ink,2.7)
		"Elite":
			_stroke(canvas,[-3,10,-8,7,-9,-3,-6,-8,0,-10,6,-8,9,-3,8,7,3,10,3,2,7,-1,0,1,-7,-1,-3,2,-3,10],ink,1.9)
			_stroke(canvas,[0,-9,0,-3],ink,2.4)
		"Boss":
			_stroke(canvas,[-8,5,-10,-6,-5,-2,0,-9,5,-2,10,-6,8,5,-8,5],ink)
			_stroke(canvas,[-8,9,8,9],ink,2.2)
			canvas.draw_circle(Vector2(0,0),1.6,ink)
		"Camp":
			_stroke(canvas,[-2,-10,10,7,-10,7,2,-10],ink)
			_stroke(canvas,[-4,7,0,0,4,7],ink)
			_stroke(canvas,[-12,8,12,8],ink)
		"Recruitment", "Party":
			canvas.draw_arc(Vector2(-3,-4),4,0,TAU,24,ink,2,true)
			_stroke(canvas,[-10,9,-10,6,-8,3,-3,2,2,3,4,6,4,9],ink)
			if key == "Recruitment":
				_stroke(canvas,[4,-1,12,-1],ink,2.1)
				_stroke(canvas,[8,-5,8,3],ink,2.1)
			else:
				_stroke(canvas,[4,-8,7,-7,8,-4,7,-1,5,0],ink)
				_stroke(canvas,[6,3,9,4,11,7,11,9],ink)
		"Treasure":
			_stroke(canvas,[-10,8,-10,-4,-7,-8,7,-8,10,-4,10,8,-10,8],ink)
			_stroke(canvas,[-10,-1,10,-1],ink)
			canvas.draw_rect(Rect2(-2,-2,4,6),ink)
			_stroke(canvas,[-6,-7,-6,-1],ink,1.45)
			_stroke(canvas,[6,-7,6,-1],ink,1.45)
		"Event":
			_stroke(canvas,[-6,-5,-4,-9,2,-10,6,-7,6,-3,0,2,0,4],ink,2.7)
			canvas.draw_circle(Vector2(0,8),1.7,ink)
		"Threat":
			_stroke(canvas,[0,-11,9,0,3,9,0,11,-3,9,-9,0,0,-11],ink)
			_stroke(canvas,[0,-6,0,3],ink,2.3)
			canvas.draw_circle(Vector2(0,6),1.15,ink)
		"Hourglass":
			_stroke(canvas,[-7,-10,-7,-6,6,6,6,10,-6,10,-6,6,7,-6,7,-10,-7,-10],ink)
			_stroke(canvas,[-9,-10,9,-10],ink)
			_stroke(canvas,[-9,10,9,10],ink)
			_stroke(canvas,[-3,-6,3,-6],ink)
			_stroke(canvas,[-3,7,0,5,3,7],ink)
		"Corruption":
			_stroke(canvas,[-11,0,-6,-5,0,-7,6,-5,11,0,6,5,0,7,-6,5,-11,0],ink,1.8)
			canvas.draw_arc(Vector2.ZERO,3.3,0,TAU,24,ink,1.8,true)
			_stroke(canvas,[0,-12,0,-8],ink)
			_stroke(canvas,[0,8,0,12],ink)
		"Legacy":
			_stroke(canvas,[-10,-8,-4,-8,0,-6,4,-8,10,-8,10,7,4,7,0,9,-4,7,-10,7,-10,-8],ink)
			_stroke(canvas,[0,-6,0,9],ink)
			for y in [-4,0,4]:
				_stroke(canvas,[-7,y,-3,y+1],ink,1.2)
				_stroke(canvas,[3,y+1,7,y],ink,1.2)
		"Dice":
			_stroke(canvas,[-10,-8,-8,-10,8,-10,10,-8,10,8,8,10,-8,10,-10,8,-10,-8],ink)
			for pos in [Vector2.ZERO,Vector2(-5,-5),Vector2(5,5),Vector2(5,-5),Vector2(-5,5)]:
				canvas.draw_circle(pos,1.55,ink)
		"Center":
			canvas.draw_arc(Vector2.ZERO,7.5,0,TAU,32,ink,1.9,true)
			canvas.draw_circle(Vector2.ZERO,2.4,ink)
			for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				canvas.draw_line(direction*6,direction*12,ink,1.8,true)
		"Check":
			_stroke(canvas,[-9,0,-3,6,9,-7],ink,2.6)
		"Left","Right","Down","Up":
			canvas.draw_set_transform(center,["Right","Down","Left","Up"].find(key)*PI/2,Vector2.ONE * (extent/24.0))
			_stroke(canvas,[-4,-8,4,0,-4,8],ink,2.6)
		"Arrow":
			_stroke(canvas,[-10,0,10,0],ink,2.1)
			_stroke(canvas,[3,-7,10,0,3,7],ink,2.1)
		"Heart":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(-10,-3),Vector2(-8,-8),Vector2(-4,-9),Vector2(0,-5),Vector2(4,-9),Vector2(8,-8),Vector2(10,-3),Vector2(8,2),Vector2(0,10),Vector2(-8,2)]),ink)
		"Energy":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(3,-11),Vector2(-9,2),Vector2(-1,2),Vector2(-4,11),Vector2(9,-2),Vector2(1,-2)]),ink)
		"Lock":
			canvas.draw_arc(Vector2(0,-3),5,PI,TAU,20,ink,2,true)
			_stroke(canvas,[-8,-2,8,-2,8,9,-8,9,-8,-2],ink)
			_stroke(canvas,[0,2,0,6],ink,2)
		"Recover":
			_stroke(canvas,[-9,0,9,0],ink,5)
			_stroke(canvas,[0,-9,0,9],ink,5)
		"Menu":
			for y in [-6,0,6]:
				_stroke(canvas,[-9,y,9,y],ink,2.2)
		"Close":
			_stroke(canvas,[-7,-7,7,7],ink,2)
			_stroke(canvas,[7,-7,-7,7],ink,2)
	canvas.draw_set_transform(Vector2.ZERO)
