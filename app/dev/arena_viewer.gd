extends "res://app/screen.gd"

signal closed

const ArenaDefinition = preload("res://combat/view/arena_definition.gd")
const VIEW = preload("res://combat/view/battle_view.tscn")
const RESOLUTIONS := [Vector2i(1920,1080), Vector2i(1280,720), Vector2i(1600,1000), Vector2i(1440,1080), Vector2i(2560,1080)]
enum Mode { IDLE, WALK, COMBAT }

var viewport := SubViewport.new()
var preview := TextureRect.new()
var view = VIEW.instantiate()
var arena = view.get_node("Arena")
var field = view.get_node("Field")
var battle: BattleSimulation
var levels: Array[ArenaDefinition] = []
var encounters: Array[EncounterDefinition] = []
var level_picker: OptionButton
var fight: OptionButton
var mode: OptionButton
var resolution: OptionButton
var layers: MenuButton
var density: OptionButton
var pause: Button
var stats: Label
var status: Label
var elapsed := 0.0
var paused := false
var zoom := 1.0
var pan := Vector2.ZERO
var top := Control.new()
var bottom := Control.new()


func _ready() -> void:
	add_child(viewport)
	viewport.gui_disable_input = true
	viewport.add_child(view)
	view.set_anchors_preset(PRESET_TOP_LEFT)
	for panel in ["Orders", "Result", "Performance", "Units"]:
		view.get_node(panel).hide()
	add_child(preview)
	preview.texture = viewport.get_texture()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.gui_input.connect(_camera_input)
	add_child(top)
	add_child(bottom)
	_toolbar()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_resize_preview(0)
	_switch(level_picker.selected)
	_restart()


func _picker(row: Control, x: int, width: int, options: Array, action: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	for option in options:
		picker.add_item(option)
	picker.position = Vector2(x,0)
	picker.size = Vector2(width,38)
	style(picker)
	row.add_child(picker)
	picker.item_selected.connect(action)
	return picker


func _toolbar() -> void:
	button(top,"Back","‹  Tools",Rect2(0,0,94,38),closed.emit)
	caption(top,"Arena Viewer",Rect2(112,0,160,38),GOLD,21,true)
	for file in ResourceLoader.list_directory("res://content/arenas"):
		if file.ends_with(".tres"):
			var resource = load("res://content/arenas/" + file)
			if resource is ArenaDefinition:
				levels.append(resource)
	levels.sort_custom(func(a,b): return a.id < b.id)
	level_picker = _picker(top,280,174,levels.map(func(a): return String(a.id).capitalize()),_switch)
	level_picker.select(levels.find(arena.DEFAULT))
	for file in ResourceLoader.list_directory("res://content/encounters"):
		if file.ends_with(".tres"):
			var resource = load("res://content/encounters/" + file)
			if resource is EncounterDefinition:
				encounters.append(resource)
	encounters.sort_custom(func(a,b): return a.title < b.title)
	fight = _picker(top,464,234,encounters.map(func(e): return e.title),_restart)
	mode = _picker(top,708,140,["Idle","Walk","Combat"],_restart)
	pause = button(top,"Pause","Pause",Rect2(858,0,100,38),_pause,true)
	button(top,"Restart","Restart",Rect2(968,0,104,38),_restart)
	button(top,"Capture","Save PNG",Rect2(1082,0,134,38),_capture)

	layers = MenuButton.new()
	layers.text = "Layers  ▾"
	layers.size = Vector2(128,38)
	style(layers)
	bottom.add_child(layers)
	layers.get_popup().hide_on_checkable_item_selection = false
	layers.get_popup().index_pressed.connect(_toggle_layer)
	caption(bottom,"Particles",Rect2(150,0,76,38),MUTED)
	density = _picker(bottom,226,112,["Off","50%","100%","200%"],_particles)
	density.select(2)
	resolution = _picker(bottom,354,178,RESOLUTIONS.map(func(r): return "%d × %d" % [r.x,r.y]),_resize_preview)
	button(bottom,"Reset","Reset view",Rect2(548,0,118,38),_reset_camera)
	caption(bottom,"Scroll to zoom   ·   Drag to pan",Rect2(686,0,250,38),MUTED)
	stats = caption(bottom,"",Rect2(930,0,286,38),GOLD)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status = caption(bottom,"",Rect2(0,43,1216,26),MUTED)


func _layout() -> void:
	fit_screen(800,1280)
	top.position = Vector2((size.x-1216)/2,22)
	bottom.position = Vector2(top.position.x,size.y-87)
	_frame_preview()


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)
	box(0,80,size.x,size.y-185,Color("080d16"))


func _resize_preview(index: int) -> void:
	# Render at the selected game resolution, cropping the battle HUD bands.
	view.size = RESOLUTIONS[index]
	viewport.size = Vector2i(arena.size)
	view.position = -arena.position
	_frame_preview()


func _frame_preview() -> void:
	var bounds := Vector2(size.x,size.y-185)
	var factor := minf(bounds.x/viewport.size.x,bounds.y/viewport.size.y)
	preview.size = Vector2(viewport.size)*factor
	preview.position = Vector2(0,80)+(bounds-preview.size)*0.5
	_camera()


func _camera_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(4,zoom*1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(1,zoom/1.15)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan += event.relative*Vector2(viewport.size)/preview.size
	_camera()


func _reset_camera() -> void:
	zoom = 1
	pan = Vector2.ZERO
	_camera()


func _camera() -> void:
	var limit := Vector2(viewport.size)*(zoom-1)*0.5
	pan = pan.clamp(-limit,limit)
	viewport.canvas_transform = Transform2D(0,Vector2.ONE*zoom,0,pan-limit)


func _switch(index: int) -> void:
	var popup := layers.get_popup()
	var disabled := []
	for i in popup.item_count:
		if not popup.is_item_checked(i):
			disabled.append(popup.get_item_text(i))
	popup.clear()
	# Only the local copy receives particle overrides.
	arena.mount(levels[index].duplicate())
	arena.advance_to(arena.distance/arena.LEG)
	field.get_node("Foreground").material = arena.material
	for card in view.cards:
		card.actor.on_water = arena.level.reflections
		card.actor.queue_redraw()
	for title in ["Characters","Sky","Ground","Foreground","Lens shader"]:
		popup.add_check_item(title)
	for i in arena.world.layers.size():
		popup.add_check_item("Scenery %d  ·  %s" % [i+1,arena.world.layers[i].name])
	for i in popup.item_count:
		popup.set_item_checked(i,popup.get_item_text(i) not in disabled)
	_particles(density.selected)
	_apply_layers()
	if battle:
		field._frame(battle.state.tick)


func _particles(index: int) -> void:
	var source := levels[level_picker.selected]
	var ratio: float = [0.0,0.5,1.0,2.0][index]
	arena.world.particle_density = ratio
	arena.level.fireflies = roundi(source.fireflies*ratio)
	arena.level.pollen = roundi(source.pollen*ratio)
	arena.level.ember_sources = source.ember_sources if index else PackedFloat32Array()
	field.redraw_layers()


func _toggle_layer(index: int) -> void:
	var popup := layers.get_popup()
	popup.set_item_checked(index,not popup.is_item_checked(index))
	_apply_layers()


func _apply_layers() -> void:
	var popup := layers.get_popup()
	field.get_node("Actors").visible = popup.is_item_checked(0)
	arena.backdrop.visible = popup.is_item_checked(1)
	arena.court.visible = popup.is_item_checked(2)
	field.get_node("Foreground").visible = popup.is_item_checked(3)
	arena.material.shader = arena.level.lens if popup.is_item_checked(4) else null
	for i in arena.world.layers.size():
		arena.world.layers[i].visible = popup.is_item_checked(i+5)
	arena.present(field.clock,field.lit)


func _restart(_index := 0) -> void:
	elapsed = 0
	battle = BattleSimulation.new(encounters[fight.selected],PriorityAI.new())
	var route: Array[EncounterDefinition] = []
	view.set_stage(0,route,arena.level)
	view.bind(battle.state)
	field.previous_clock = 0
	view.refresh(battle.events)
	if mode.selected == Mode.WALK:
		_preview_walk()
	pause.text = "Pause"
	paused = false


func _preview_walk() -> void:
	# Travel approaches stage_index from the preceding stage. Keep distant
	# layers moving through the loop instead of rewinding every three seconds.
	var legs := elapsed/3.0
	view.stage_index = floori(legs)+1
	view.travel(fmod(legs,1.0),elapsed)


func _pause() -> void:
	paused = not paused
	pause.text = "Resume" if paused else "Pause"


func _process(delta: float) -> void:
	stats.text = "%d FPS    ·    %d draw calls    ·    %d%%" % [Engine.get_frames_per_second(),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),roundi(zoom*100)]
	if paused:
		return
	elapsed += delta
	match mode.selected:
		Mode.IDLE:
			field.time_offset = elapsed
			field.refresh()
			for card in view.cards:
				card.actor.clock = elapsed
				card.actor.queue_redraw()
		Mode.WALK:
			_preview_walk()
		Mode.COMBAT:
			battle.advance(delta)
			view.refresh(battle.events)
			if battle.state.outcome:
				_pause()


func _capture(path := "") -> void:
	await RenderingServer.frame_post_draw
	if path.is_empty():
		path = "user://%s-%s-%d.png" % [arena.level.id,Time.get_datetime_string_from_system().replace(":","-"),Time.get_ticks_msec()]
	var error := viewport.get_texture().get_image().save_png(path)
	status.text = ProjectSettings.globalize_path(path) if error == OK else error_string(error)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
