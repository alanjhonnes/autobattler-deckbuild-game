extends "res://party/skill_icon.gd"

var fraction := 0.0
var stacks := 0
var fallback := SkillVisual.new()
const Inspect = preload("res://app/inspect.gd")
var hit_area := Control.new()
var active: StatusInstance
var total_potency := 0
var full_duration := 0


func _init() -> void:
	hit_area.position = Vector2(-22,-22)
	hit_area.size = Vector2(44,44)
	hit_area.mouse_filter = MOUSE_FILTER_PASS
	hit_area.set_meta("inspect_timer",_duration_text)
	add_child(hit_area)


func _duration_text() -> String:
	var parts := PackedStringArray()
	if active is EmpowermentState: parts.append("%d uses left" % active.uses)
	for state in active.triggers:
		var info := state.details()
		if info: parts.append(info)
	if active.timed:
		var seconds := ceilf(active.remaining * 10.0 / BattleState.HZ) / 10.0
		parts.append(("Next stack expires in %.1fs" if stacks > 1 else "%.1fs remaining") % seconds)
	else: parts.append("No time limit")
	return " · ".join(parts)


func sync(status: StatusInstance, count: int, potency: int, styles: Array[Dictionary]) -> void:
	var previous_visual := visual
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
	var stack_count := count if data.stacking == StatusDefinition.Stacking.INDEPENDENT else 0
	if active != status or stacks != stack_count or total_potency != potency or full_duration != status.duration_ticks or previous_visual != visual:
		active = status
		stacks = stack_count
		total_potency = potency
		full_duration = status.duration_ticks
		Inspect.bind(hit_area,Inspect.Content.status_info(status,count,potency,visual))
	show()
	update_timer()
	queue_redraw()


func update_timer() -> void:
	var value := float(active.remaining) / (active.duration_ticks + active.extension_ticks) if active.duration_ticks > 0 else 0.0
	if fraction != value:
		fraction = value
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
