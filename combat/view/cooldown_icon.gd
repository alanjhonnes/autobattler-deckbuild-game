extends "res://party/skill_icon.gd"

## Normalized clockwise reveal. The owner supplies progress from its own clock.
var progress := 1.0:
	set(value):
		value = clampf(value,0.,1.)
		if value != progress:
			progress = value
			queue_redraw()


func _draw() -> void:
	super()
	# Some weapon symbols rotate their drawing coordinates.
	draw_set_transform(Vector2.ZERO)
	if progress >= 1.0:
		return
	const SHADE := Color("030814cc")
	if progress <= 0.0:
		draw_rect(Rect2(-20,-20,40,40),SHADE)
		return
	# Intersect the sweep with the square so the corners darken too.
	var direction := Vector2.UP.rotated(TAU*progress)
	var tip := direction*(20./maxf(absf(direction.x),absf(direction.y)))
	var polygon := PackedVector2Array([Vector2.ZERO,tip])
	var corners := [Vector2(20,-20),Vector2(20,20),Vector2(-20,20),Vector2(-20,-20)]
	for i in 4:
		if progress < (2*i+1)/8.0:
			polygon.append(corners[i])
	polygon.append(Vector2(0,-20))
	draw_colored_polygon(polygon,SHADE)
	draw_line(Vector2.ZERO,tip,Color("ffdf9f"),1.3,true)
