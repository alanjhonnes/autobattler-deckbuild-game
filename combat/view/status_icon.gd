extends "res://party/skill_icon.gd"

var fraction := 0.0
var stacks := 0
var fallback := SkillVisual.new()


func sync(status: StatusInstance, count: int, styles: Array[Dictionary]) -> void:
	var data := status.definition
	var source_visual: SkillVisual
	if status.source_id >= 0 and status.source_id < styles.size():
		source_visual = styles[status.source_id].get(status.skill_id)
	if data.icon or not source_visual:
		fallback.icon = data.icon if data.icon else &"seal"
		fallback.tint = data.tint
		visual = fallback
	else:
		visual = source_visual
	accessibility_name = data.title
	stacks = count if data.stacking == StatusDefinition.Stacking.INDEPENDENT else 0
	fraction = float(status.remaining) / status.duration_ticks if status.duration_ticks > 0 else 0.0
	show()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-22,-22,44,44),Color("050917"))
	draw_rect(Rect2(-18,-18,36,36),Color("122038"))
	_draw_symbol()
	# Hammer and sword symbols rotate their drawing coordinates.
	draw_set_transform(Vector2.ZERO)
	# Consume the perimeter clockwise from twelve o'clock.
	var path := PackedVector2Array([Vector2(0,-20),Vector2(-20,-20),Vector2(-20,20),
		Vector2(20,20),Vector2(20,-20),Vector2(0,-20)])
	var length := 160.0 * fraction
	for i in range(1,path.size()):
		if length <= 0:
			break
		var start := path[i-1]
		draw_line(start,start.move_toward(path[i],length),visual.tint,4)
		length -= start.distance_to(path[i])
	if stacks:
		var font := ThemeDB.fallback_font
		var point := Vector2(0,17)
		draw_string_outline(font,point,str(stacks),HORIZONTAL_ALIGNMENT_RIGHT,17,21,5,Color("050917"))
		draw_string(font,point,str(stacks),HORIZONTAL_ALIGNMENT_RIGHT,17,21,Color.WHITE)
