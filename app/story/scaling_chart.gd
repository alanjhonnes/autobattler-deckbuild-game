extends "res://combat/view/ink.gd"

const Preview = preload("res://app/story/build_preview.gd")
var preview: Preview
var index: int
var attributes: Array

func _init(source: Preview, effect: int, keys: Array) -> void:
	super()
	preview = source
	index = effect
	attributes = keys
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(320,37+148*keys.size())
	z_index = 20

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("091426"))
	draw_rect(Rect2(Vector2.ZERO,size),GOLD,false,1)
	label(13,24,preview.skill.title+" · "+preview.label(index),15,IVORY)
	for i in attributes.size():
		_plot(attributes[i],39+148*i)

func _plot(key: String, y: int) -> void:
	var points := preview.series(index,key)
	var current := int(preview.ranks.get(key,0))
	var low := float(Array(points).min())
	var high := float(Array(points).max())
	label(13,y+12,key,14,MINT)
	label(155,y+12,"Rank %d   ·   %s" % [current,Preview.number(points[current])],14,GOLD,false,148,HORIZONTAL_ALIGNMENT_RIGHT)
	var curve := PackedVector2Array()
	for step in 3:
		var value := lerpf(low,high,step*.5)
		var line := y+116-step*43
		draw_line(Vector2(54,line),Vector2(300,line),LINE)
		label(5,line+5,Preview.number(value),12,MUTED,false,43,HORIZONTAL_ALIGNMENT_RIGHT)
	for rank in points.size():
		var x := 54+246.*rank/(points.size()-1)
		var fraction := inverse_lerp(low,high,points[rank]) if low!=high else .5
		curve.append(Vector2(x,y+116-86*fraction))
		if rank%5==0: label(x-10,y+135,str(rank),12,MUTED,false,20,HORIZONTAL_ALIGNMENT_CENTER)
	draw_polyline(curve,MINT,2,true)
	for p in curve: draw_circle(p,2.3,MINT)
	draw_dashed_line(curve[current],Vector2(curve[current].x,y+116),GOLD)
	draw_circle(curve[current],5,GOLD)
