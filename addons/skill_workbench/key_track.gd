@tool
extends Control

## Component progress and projectile elevation use normalized time. Move a
## private copy during the gesture, then replace the field once on release.
signal changed(value: Resource)
var draft: Resource
var active := -1
var color: ColorPickerButton
var dragged := false

func bind(value: Resource, scale_factor: float) -> void:
	draft = value.duplicate()
	custom_minimum_size.y = (45 if value is Gradient else 82)*scale_factor
	tooltip_text = "Double-click to add a point. Drag to move. Right-click a point to remove it."
	clip_contents = true
	if value is Gradient:
		color = ColorPickerButton.new()
		add_child(color)
		color.custom_minimum_size = Vector2(36,28)*scale_factor
		color.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
		color.tooltip_text = "Edit selected color stop"
		active = 0
		color.color = draft.get_color(active)
		color.popup_closed.connect(func():
			if active >= 0 and color.color != draft.get_color(active):
				draft.set_color(active,color.color)
				_commit()
		)

func _area() -> Rect2:
	var space := color.size.x+8 if draft is Gradient else 0.0
	return Rect2(8,8,maxf(1,size.x-16-space),maxf(1,size.y-16))

func _count() -> int:
	return draft.get_point_count() if draft is Gradient else draft.point_count

func _time(i: int) -> float:
	return draft.get_offset(i) if draft is Gradient else draft.get_point_position(i).x

func _position(i: int) -> Vector2:
	var point := Vector2(_time(i),.5)
	if draft is Curve:
		point.y = 1-inverse_lerp(draft.min_value,draft.max_value,draft.get_point_position(i).y)
	var area := _area()
	return area.position + area.size*point

func _draw() -> void:
	if not draft: return
	var area := _area()
	draw_rect(area.grow(5),Color("111b2b"))
	if draft is Gradient:
		for i in ceili(area.size.x):
			var x := area.position.x+i
			var a := Vector2(x,area.position.y)
			var b := Vector2(x,area.end.y)
			draw_line(a,b,Color("465366") if i%16 < 8 else Color("1a2536"))
			draw_line(a,b,draft.sample(i/area.size.x))
	else:
		var line := PackedVector2Array()
		for i in 101:
			var x := i*.01
			var y := inverse_lerp(draft.min_value,draft.max_value,draft.sample(x))
			line.append(area.position+Vector2(x,1-y)*area.size)
		draw_polyline(line,Color("72dcca"),2,true)
	for i in _count():
		var point := _position(i)
		draw_circle(point,6,Color("091223"))
		draw_circle(point,4,Color("ffb86c") if i == active else Color.WHITE)

func _commit() -> void:
	changed.emit(draft)
	draft = draft.duplicate()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var area := _area()
	if event is InputEventMouseMotion and active >= 0 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var point: Vector2 = (event.position-area.position)/area.size
		var low := _time(active-1)+.0001 if active else 0.0
		var high := _time(active+1)-.0001 if active+1 < _count() else 1.0
		if low > high: return
		var time := clampf(point.x,low,high)
		if draft is Gradient:
			draft.set_offset(active,time)
		else:
			draft.set_point_offset(active,time)
			draft.set_point_value(active,lerpf(draft.min_value,draft.max_value,clampf(1-point.y,0,1)))
		dragged = true
		queue_redraw()
		return
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	accept_event()
	if not event.pressed:
		if dragged: _commit()
		dragged = false
		return
	active = -1
	for i in _count():
		if _position(i).distance_to(event.position) <= 9:
			active = i
			break
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if active >= 0 and _count() > 2:
			draft.remove_point(active)
			active = -1
			_commit()
	elif active < 0 and event.double_click:
		var uv: Vector2 = ((event.position-area.position)/area.size).clamp(Vector2.ZERO,Vector2.ONE)
		for i in _count():
			if is_equal_approx(_time(i),uv.x): return
		if draft is Gradient: draft.add_point(uv.x,draft.sample(uv.x))
		else: draft.add_point(Vector2(uv.x,lerpf(draft.min_value,draft.max_value,1-uv.y)))
		_commit()
	if draft is Gradient:
		color.disabled = active < 0
		if active >= 0: color.color = draft.get_color(active)
	queue_redraw()
