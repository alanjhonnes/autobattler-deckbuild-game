extends "res://combat/view/ink.gd"

signal picked(id: int)

const Terrain = preload("res://expedition/terrain.gd")
const Run = preload("res://expedition/run.gd")
const COLORS := [Color("ace5a0"),Color("ffb273"),Color("b9c8ff")]
const Emblem = preload("res://expedition/emblem.gd")
const INK := Color("091426")
const DANGER := Color("ff6898")
var terrain := Terrain.new()
var game: Run
var selected := -1
var hover := -1
var view := SubViewport.new()
var visibility: Array[int] = []
var points: Array[Vector2] = []
var trails: Array[Dictionary] = []
var tags: Array[Rect2] = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
	mouse_exited.connect(_clear_hover)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	game.world.passes.clear()
	game.world.bridges.clear()
	view.size = Vector2i(size)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	view.add_child(terrain)
	for id in game.world.sites.size():
		visibility.append(game.world.distance(id,game.cleared))
	for i in visibility.size():
		if visibility[i]>1:
			continue
		for j in game.world.sites[i].links:
			if visibility[j]>2 or (j<i and visibility[j]<=1):
				continue
			var path := game.world.trail(i,j)
			trails.append({"from":i,"to":j,"path":path,"lit":visibility[i]==0 or visibility[j]==0})
	terrain.build(game.world,game.threat)
	_project()

func _project() -> void:
	terrain.orient()
	points.clear()
	for site in game.world.sites:
		points.append(terrain.screen(site.pos))
	for trail in trails:
		var route := PackedVector2Array()
		for p in trail.path:
			route.append(terrain.screen(p))
		trail["screen"] = route
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _clear_hover() -> void:
	hover = -1
	queue_redraw()

func zoom_by(factor: float, anchor: Vector2) -> void:
	var previous := terrain.zoom
	terrain.zoom = clampf(previous*factor,0.8,2.8)
	terrain.focus += (anchor-size*0.5)*Vector2(1,1.11)*terrain.camera.size/size.y*(1.0-previous/terrain.zoom)
	terrain.focus = terrain.focus.clamp(Vector2(-33,-33),Vector2(33,33))
	_project()

func reveal(id: int) -> void:
	selected = id
	if not Rect2(Vector2.ZERO,size).grow(-46).has_point(points[id]):
		terrain.focus = game.world.sites[id].pos*0.85
		_project()
	queue_redraw()

func _hit(pos: Vector2) -> int:
	var nearest := -1
	var d := 25.0
	for i in points.size():
		if not game.available(i):
			continue
		var distance := points[i].distance_to(pos)
		if distance < d:
			nearest = i
			d = distance
	return nearest

func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var step := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
		if step:
			accept_event()
			for n in range(1,points.size()+1):
				var target := posmod(selected+n*step,points.size())
				if game.available(target):
					picked.emit(target)
					break
	elif event is InputEventMouseMotion:
		if event.button_mask & (MOUSE_BUTTON_MASK_MIDDLE|MOUSE_BUTTON_MASK_RIGHT):
			terrain.focus -= event.relative*Vector2(1,1.11)*terrain.camera.size/size.y
			terrain.focus = terrain.focus.clamp(Vector2(-33,-33),Vector2(33,33))
			_project()
		var target := _hit(event.position)
		if hover != target:
			hover = target
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover >= 0 else CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var id := _hit(event.position)
				if id >= 0:
					picked.emit(id)
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				zoom_by(1.13 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.13,event.position)

func center() -> void:
	terrain.focus = Vector2.ZERO
	terrain.zoom = 1
	_project()

func _draw() -> void:
	if not points:
		return
	draw_texture_rect(view.get_texture(),Rect2(Vector2.ZERO,size),false)
	var world := game.world
	for trail in trails:
		var marked: bool = trail.lit and (trail.from==selected or trail.to==selected)
		draw_polyline(trail.screen,Color("061020df"),7 if marked else 5,true)
		var tint := Color("fff2bc") if marked else GOLD if trail.lit else Color("c8d3d7ac")
		draw_polyline(trail.screen,tint,3.5 if marked else 2.1,true)
	# Dim unexplored areas without concealing the island's silhouette.
	for i in points.size():
		if visibility[i] < 3:
			continue
		for j in 10:
			draw_circle(points[i],(100-j*9)*terrain.zoom,Color(0.08,0.115,0.19,0.022))
	var landmarks: Array[int] = []
	for i in points.size():
		var boss: bool = world.sites[i].kind=="Boss"
		if not boss and visibility[i]>2:
			continue
		if i != hover and i != selected:
			_marker(i)
		if boss and visibility[i]!=0 and i!=selected and i!=hover:
			landmarks.append(i)
	tags.clear()
	if selected>=0:
		_marker(selected)
		_tag(selected)
	if hover>=0 and hover!=selected:
		_marker(hover)
		_tag(hover)
	for id in landmarks:
		_tag(id)
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO,size),Color(GOLD,0.65),false,1.5)

func _tint(id: int) -> Color:
	if visibility[id]==0:
		return MINT
	if game.world.sites[id].kind=="Boss":
		return ROSE if id==game.world.boss else GOLD
	return COLORS[game.world.sites[id].region]

func _marker(id: int) -> void:
	var pos := points[id]
	var site := game.world.sites[id]
	var ready := game.available(id)
	var boss: bool = site.kind=="Boss"
	var cleared := visibility[id]==0
	var radius := 21.0 if boss else 18.5 if ready else 13.0
	if cleared:
		radius = 12
	var tint := _tint(id)
	var selected_here := id==selected or id==hover
	var corrupted := game.world.corrupted(id,game.threat) and not cleared and (ready or boss)
	var color := DANGER if corrupted else GOLD
	if selected_here:
		for i in 5:
			draw_circle(pos,radius+6+3*i,Color(color,0.09))
		draw_circle(pos,radius+6,INK,false,4,true)
		draw_circle(pos,radius+6,IVORY,false,2,true)
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var p: Vector2 = pos + dir*(radius+6)
			diamond(p.x,p.y,4,IVORY)
	draw_circle(pos+Vector2(0,2),radius+3,Color("061120b0"),true,-1,true)
	draw_circle(pos,radius+2,INK,true,-1,true)
	draw_circle(pos,radius,tint if ready else INK,true,-1,true)
	draw_circle(pos,radius,tint,false,1.7,true)
	if ready:
		draw_arc(pos,radius-2.3,PI*1.1,PI*1.86,26,Color(1,1,1,0.6),1.5,true)
	if corrupted:
		draw_circle(pos,radius+2.2,DANGER,false,2.7,true)
	var kind: String = "Check" if cleared else site.kind
	Emblem.paint(self,kind,pos,radius*1.19,INK if ready else tint)

func _tag(id: int) -> void:
	var title := game.world.title(id)
	var pos := points[id]
	var w := ceilf(ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+20
	var bounds := Rect2(Vector2.ZERO,size).grow(-3)
	for offset in [Vector2(-w/2,30),Vector2(-w/2,-56),Vector2(32,-13),Vector2(-w-32,-13),Vector2(12,-48),Vector2(-w-12,25)]:
		var rect := Rect2((pos+offset).round(),Vector2(w,26))
		if not bounds.encloses(rect):
			continue
		var overlaps := false
		for tag in tags:
			if tag.grow(2).intersects(rect):
				overlaps = true
				break
		if overlaps:
			continue
		for k in points.size():
			if k!=id and (visibility[k]<=2 or game.world.sites[k].kind=="Boss") and rect.grow(21).has_point(points[k]):
				overlaps = true
				break
		if not overlaps:
			tags.append(rect)
			draw_rect(rect,Color("081321f5"))
			draw_rect(rect,Color(_tint(id),0.42),false,1)
			label(rect.position.x,rect.position.y+18,title,14,_tint(id),false,w,HORIZONTAL_ALIGNMENT_CENTER)
			break
