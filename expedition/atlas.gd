extends "res://combat/view/ink.gd"

signal picked(id: int)

const Terrain = preload("res://expedition/terrain.gd")
const Run = preload("res://expedition/run.gd")
const COLORS := [Color("ace5a0"),Color("ffb273"),Color("b9c8ff")]
const SYMBOL := {"Battle":"B","Elite":"E","Treasure":"T","Camp":"C","Recruitment":"+","Event":"?","Boss":"♛","Sanctuary":"S"}
var terrain := Terrain.new()
var game: Run
var selected := -1
var hover := -1
var view := SubViewport.new()
var visibility: Array[int] = []
var points: Array[Vector2] = []
var trails: Array[Dictionary] = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL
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
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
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
		hover = _hit(event.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover >= 0 else CURSOR_ARROW
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var id := _hit(event.position)
				if id >= 0:
					picked.emit(id)
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				var previous := terrain.zoom
				terrain.zoom = clampf(previous*(1.13 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.885),0.8,2.8)
				terrain.focus += (event.position-size*0.5)*Vector2(1,1.11)*68.0/size.y*(1.0/previous-1.0/terrain.zoom)
				terrain.focus = terrain.focus.clamp(Vector2(-33,-33),Vector2(33,33))
				_project()

func center() -> void:
	terrain.focus = Vector2.ZERO
	terrain.zoom = 1
	_project()

func _draw() -> void:
	if not points:
		return
	draw_texture_rect(view.get_texture(),Rect2(Vector2.ZERO,size),false)
	if has_focus():
		draw_rect(Rect2(Vector2.ZERO,size),GOLD,false,2)
	var world := game.world
	for trail in trails:
		var route := PackedVector2Array()
		for p in trail.path:
			route.append(terrain.screen(p))
		draw_polyline(route,Color("122334da"),5,true)
		draw_polyline(route,GOLD if trail.lit else Color("b7c9d489"),2.2,true)
	# Mist softens unexplored terrain without concealing the shape of the island.
	for i in points.size():
		if visibility[i] < 3:
			continue
		for j in 10:
			draw_circle(points[i],(100-j*9)*terrain.zoom,Color(0.08,0.115,0.19,0.022))
	for i in points.size():
		var site := world.sites[i]
		var boss: bool = site.kind == "Boss"
		if visibility[i] > 2 and not boss:
			continue
		var pos := points[i]
		var ready := game.available(i)
		var tint: Color = COLORS[site.region]
		if boss:
			tint = ROSE if i == world.boss else GOLD
		if visibility[i] == 0:
			tint = MINT
		var radius := 18.0 if ready or boss else 12.0
		if i == selected or i == hover:
			draw_circle(pos,radius+7,GOLD,false,2.5,true)
		if world.corrupted(i,game.threat) and (ready or boss):
			draw_circle(pos,radius+3,Color("ff5086"),false,3.0,true)
		draw_circle(pos,radius+2,Color("07121c"),true,-1,true)
		draw_circle(pos,radius,tint if ready else Color("132039"),true,-1,true)
		draw_circle(pos,radius,tint,false,1.6,true)
		var glyph: String = SYMBOL[site.kind] if visibility[i] else "✓"
		label(pos.x-18,pos.y+6,glyph,17 if ready or boss else 13,Color("0d1b28") if ready else tint,false,36,HORIZONTAL_ALIGNMENT_CENTER)
		if boss or i == hover:
			var title := world.title(i)
			var w := ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+18
			for delta in [Vector2(-w/2,25),Vector2(-w/2,-50),Vector2(26,-12),Vector2(-w-26,-12)]:
				var rect := Rect2(pos+delta,Vector2(w,23))
				var overlaps := false
				for k in points.size():
					if k!=i and (visibility[k]<=2 or world.sites[k].kind=="Boss") and rect.grow(21).has_point(points[k]):
						overlaps = true
						break
				if not overlaps and Rect2(Vector2.ZERO,size).encloses(rect):
					draw_rect(rect,Color("081423ea"))
					label(rect.position.x,rect.position.y+17,title,14,tint,false,w,HORIZONTAL_ALIGNMENT_CENTER)
					break
