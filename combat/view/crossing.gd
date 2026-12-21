extends Node2D

## Cache each band of terrain in a separate canvas item. Only transforms move.
const LEG := 660.0
var ridge: Node2D
var woods: Node2D
var bridge: Node2D


func _ready() -> void:
	for i in 3:
		var band := Terrain.new()
		band.depth = i
		add_child(band)
		var repeat := Terrain.new()
		repeat.depth = i
		repeat.position.x = [1680,2100,2860][i]
		band.add_child(repeat)
		match i:
			0: ridge = band
			1: woods = band
			2: bridge = band


func advance_to(stage: float) -> void:
	ridge.position.x = -fmod(roundf(stage * LEG * 0.22),1680.0)
	woods.position.x = -fmod(roundf(stage * LEG * 0.58),2100.0)
	bridge.position.x = -fmod(roundf(stage * LEG),2860.0)


class Terrain extends Node2D:
	var depth := 0
	var rng := RandomNumberGenerator.new()
	const LAMPS := [54,362,911,1226,1578,2028,2460,2780]

	func box(x: float, y: float, w: float, h: float, color: Color) -> void:
		draw_rect(Rect2(x, y, w, h), color)


	func glow(p: Vector2, radius: float, color: Color) -> void:
		for i in range(16, 0, -1):
			draw_circle(p, radius * i / 16.0, Color(color, 0.032))


	func pine(x: int, foot: int, height: int, color: Color) -> void:
		box(x - 2, foot - height, 5, height, color)
		for j in range(4, height, 4):
			var y := foot - height + j
			var span := int(j * (0.13 + 0.07 * fmod(j, height / 5.0) / (height / 5.0)))
			for side in [-1, 1]:
				var width := span + rng.randi_range(-3, 4)
				box(x if side == 1 else x - width, y, width, 5, color)
				box(x + side * width, y + 3, 3, rng.randi_range(2, 8), color)


	func lantern(x: int, y: int) -> void:
		box(x - 3, y, 6, 385 - y, Color("171729"))
		box(x - 10, y - 13, 20, 28, Color("281e30"))
		box(x - 14, y - 15, 28, 5, Color("100f20"))
		box(x - 6, y - 21, 12, 6, Color("171529"))
		box(x - 6, y - 9, 12, 19, Color("ff983d"))
		box(x - 3, y - 7, 6, 15, Color("fff4af"))
		glow(Vector2(x,y), 67, Color("fb8031"))


	func _draw() -> void:
		rng.seed = 924 + depth
		match depth:
			0: _ridge()
			1: _woods()
			2: _bridge()


	func _ridge() -> void:
		for y in range(76, 330, 3):
			box(0, y, 1690, 3, Color("131d3a").lerp(Color("749bb4"), (y - 76) / 254.0))
		for i in 180:
			box(rng.randi_range(0,1690), rng.randi_range(82,250), 2, 2, Color(0.85,0.92,1,rng.randf_range(0.2,0.8)))
		var moon := Vector2(642, 169)
		glow(moon, 92, Color("80e4ff"))
		draw_circle(moon, 45, Color("ccf1f6"))
		draw_circle(moon, 40, Color("e0fcfa"))
		for i in 45:
			box(rng.randi_range(30,1610), rng.randi_range(156,243), rng.randi_range(20,195), rng.randi_range(2,7), Color("87aecd42"))
		for layer in 3:
			var color: Color = [Color("415679"), Color("2b4162"), Color("1d314e")][layer]
			for x in range(0,1690,4):
				var a := x * 0.012 + layer * 5.3
				var y := 220 + 32 * layer + int(34 * sin(a) + 13 * sin(a * 2.1) + 6 * cos(a * 4.1)) + rng.randi_range(-3,3)
				y = mini(313, y)
				box(x, y, 4, 330-y, color)
				if layer == 2 and x % 12 == 0:
					pine(x,y+10,rng.randi_range(14,46),color)
		# Distant ruined keep and lit windows.
		for tower in [Vector3i(428,207,38),Vector3i(457,163,26),Vector3i(482,194,22),Vector3i(408,192,14)]:
			var stone := Color("233653")
			box(tower.x,tower.y,tower.z,315-tower.y,stone)
			for x in range(tower.x,tower.x+tower.z,8):
				box(x,tower.y-6,5,6,stone)
			for y in range(tower.y+12,265,20):
				box(tower.x+6,y,3,7,Color("deab71"))
		for y in range(310, 380, 2):
			box(0,y,1690,2,Color("284969").lerp(Color("101d33"),(y-310)/70.0))
			for i in 6:
				box(rng.randi_range(0,1660),y,rng.randi_range(10,94),2,Color("83c8e630"))
			box(625 + rng.randi_range(-38,38),y,rng.randi_range(10,72),2,Color("a0e3f497"))


	func _woods() -> void:
		for edge in [0,1280,2110]:
			for i in 17:
				var x := absi(edge - rng.randi_range(0,375))
				pine(x,330,rng.randi_range(60,195),Color("15253e"))
			for x in [15,68,110,174]:
				pine(absi(edge-x),365,295-x,Color("0d192c"))


	func _bridge() -> void:
		for i in 4:
			var x := 0
			while x < 2880:
				var w := rng.randi_range(55,117)
				box(x,352+i*8,w-3,7,Color("23334b").lightened(rng.randf_range(0.0,0.08)))
				x += w
		for x in LAMPS:
			lantern(x,320)
		for x in [1430,1820,2220,2350,2660]:
			box(x-5,237,10,138,Color("13162a"))
			box(x-10,244,70,5,Color("101528"))
			box(x+10,249,37,69,Color("7f3547"))
			for j in 18:
				box(x+10+j,318+j,37-2*j,1,Color("7f3547"))
			for j in 23:
				var w := 12-absi(j-11)
				box(x+28-w,269+j,2*w,1,Color("dda35e"))
		# Wet flagstones.
		box(0,379,2880,90,Color("0e1625"))
		for row in 7:
			var x := -rng.randi_range(1,120)
			while x < 2880:
				var y := 379 + row * 13
				var w := rng.randi_range(68,152)
				var c := Color("364962").lerp(Color("111728"), row/7.0)
				box(x,y,w-3,11,c.lightened(rng.randf_range(0,0.045)))
				box(x,y,rng.randi_range(20,w-4),2,Color("98c3d943"))
				x += w
			for lamp in LAMPS:
				box(lamp+rng.randi_range(-35,10),379+row*13+4,rng.randi_range(10,55),2,Color("ffae615b"))
		for y in range(425,470):
			box(0,y,2880,1,Color(0.04,0.06,0.1,(y-425)/45.0))
