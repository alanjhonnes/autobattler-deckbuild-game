extends "res://app/screen.gd"

signal closed

const ArenaDefinition = preload("res://combat/view/arena_definition.gd")
const SPEEDS := [0.1,0.25,0.5,1.0,2.0]
const LENGTHS := [126,60,60,36,48]
enum Clip { IDLE, WALK, ATTACK, HIT, DEFEAT }

# Measure the transformed pixel blocks without including shadows or reflections.
class PreviewActor extends "res://combat/view/pixel_actor.gd":
	var guides := false
	var bounds := Rect2()
	var pose := Transform2D.IDENTITY

	func _pose(transform_2d: Transform2D) -> void:
		pose = transform_2d
		super._pose(transform_2d)

	func block(x: int, y: int, w: int, h: int, color: Color) -> void:
		if guides and not reflecting and alive:
			var rect := pose * Rect2(x,y,w,h)
			bounds = bounds.merge(rect) if bounds.has_area() else rect
		super.block(x,y,w,h,color)

	func _draw() -> void:
		bounds = Rect2()
		super._draw()
		if not guides or not alive:
			return
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_rect(bounds,Color("8fbfff"),false,1.0)
		var points := [Vector2.ZERO, (chest()-position)/scale, (weapon_tip()-position)/scale]
		for i in points.size():
			draw_circle(points[i],5,OUT)
			draw_circle(points[i],3,[Color.WHITE,MINT,GOLD][i])


var units: Array[CombatantDefinition] = []
var weapons: Array[WeaponDefinition] = []
var levels: Array[ArenaDefinition] = []
var actors: Array[PreviewActor] = []
var unit_pickers: Array[OptionButton] = []
var weapon_pickers: Array[OptionButton] = []
var flip: Array[Button] = []
var arena = preload("res://combat/view/arena.tscn").instantiate()
var foreground := TextureRect.new()
var stage := Control.new()
var header := Control.new()
var footer := Control.new()
var background: OptionButton
var clip: OptionButton
var speed: OptionButton
var zoom: OptionButton
var guides: Button
var loop: Button
var play: Button
var track := HSlider.new()
var readout: Label
var frame_time := 0.0
var paused := false


func _ready() -> void:
	_load_content()
	add_child(stage)
	stage.clip_contents = true
	stage.size = Vector2(1280,560)
	stage.add_child(arena)
	arena.fit(Rect2(Vector2.ZERO,stage.size))
	for i in 2:
		var actor := PreviewActor.new()
		actors.append(actor)
		stage.add_child(actor)
	foreground.texture = arena.foreground.get_texture()
	foreground.material = arena.material
	foreground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foreground.size = stage.size
	stage.add_child(foreground)
	add_child(header)
	add_child(footer)
	_controls()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_background()
	_select_unit(0,0)
	_select_unit(0,1)
	_clip_changed(0)


func _load_content() -> void:
	for folder in ["units","weapons","arenas"]:
		var path: String = "res://content/" + folder + "/"
		for file in ResourceLoader.list_directory(path):
			if not file.ends_with(".tres"):
				continue
			var resource = load(path+file)
			if resource is CombatantDefinition and resource.appearance:
				units.append(resource)
			elif resource is WeaponDefinition and resource.shape != WeaponDefinition.Shape.NONE:
				weapons.append(resource)
			elif resource is ArenaDefinition:
				levels.append(resource)
	units.sort_custom(func(a,b): return a.title < b.title)
	weapons.sort_custom(func(a,b): return a.title < b.title)
	levels.sort_custom(func(a,b): return String(a.id) < String(b.id))


func _layout() -> void:
	fit_screen(800,1280)
	header.position = Vector2((size.x-1232)/2,14)
	footer.position = Vector2(header.position.x,size.y-119)
	var factor := minf(size.x/1280,(size.y-250)/560)
	stage.scale = Vector2.ONE*factor
	stage.position = (size-stage.size*factor)/2-Vector2(0,5)


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)
	box(0,120,size.x,size.y-250,Color("090f1c"))
	box(0,119,size.x,1,EDGE)
	box(0,size.y-130,size.x,1,EDGE)


func _picker(parent: Control, rect: Rect2, items: Array, callback: Callable) -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	for item in items:
		picker.add_item(item)
	picker.position = rect.position
	picker.size = rect.size
	style(picker)
	for mode in ["normal","hover","pressed","focus","disabled"]:
		picker.get_theme_stylebox(mode).content_margin_left = 10
	parent.add_child(picker)
	picker.item_selected.connect(callback)
	return picker


func _toggle(parent: Control, title: String, rect: Rect2, enabled := false) -> Button:
	var item := button(parent,title,title,rect,_render)
	item.toggle_mode = true
	var update := func(on: bool):
		style(item,false,on)
		item.text = title + ("  ✓" if on else "")
	item.toggled.connect(update)
	item.button_pressed = enabled
	return item


func _controls() -> void:
	button(header,"Menu","‹  Tools",Rect2(0,0,94,38),closed.emit)
	caption(header,"Character & Animation",Rect2(116,0,340,38),GOLD,24,true)
	caption(header,"Backdrop",Rect2(541,0,86,38),MUTED)
	background = _picker(header,Rect2(627,0,175,38),["Studio"]+levels.map(func(a): return String(a.id).capitalize()),_background)
	caption(header,"Scale",Rect2(830,0,56,38),MUTED)
	zoom = _picker(header,Rect2(886,0,120,38),["1×","1.5×","2×"],_render)
	zoom.select(1)
	guides = _toggle(header,"Bounds & points",Rect2(1022,0,210,38))
	for i in 2:
		var x := i*626
		caption(header,["A","B"][i],Rect2(x,55,28,38),GOLD,19)
		var titles := units.map(func(u): return u.title)
		if i == 1:
			titles.push_front("No comparison")
		var picker := _picker(header,Rect2(x+28,55,188,38),titles,_select_unit.bind(i))
		if i == 0:
			picker.select(titles.find("Warrior"))
		unit_pickers.append(picker)
		weapon_pickers.append(_picker(header,Rect2(x+226,55,242,38),["Default"]+weapons.map(func(w): return w.title),_render))
		flip.append(_toggle(header,"Flip",Rect2(x+478,55,128,38)))
	clip = _picker(footer,Rect2(0,0,164,38),["Idle","Walk","Attack","Hit","Defeat"],_clip_changed)
	speed = _picker(footer,Rect2(176,0,100,38),["0.1×","0.25×","0.5×","1×","2×"],_render)
	speed.select(3)
	loop = _toggle(footer,"Loop",Rect2(288,0,100,38),true)
	button(footer,"Previous","−1",Rect2(400,0,56,38),_step.bind(-1))
	play = button(footer,"Play","Pause",Rect2(464,0,100,38),_play,true)
	button(footer,"Next","+1",Rect2(572,0,56,38),_step.bind(1))
	button(footer,"Restart","Restart",Rect2(640,0,100,38),_restart)
	readout = caption(footer,"",Rect2(766,0,466,38),IVORY,16)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	track.position = Vector2(0,49)
	track.size = Vector2(1232,24)
	track.step = 1
	track.value_changed.connect(_seek)
	footer.add_child(track)
	caption(footer,"Space   Play / pause       ←  →   Step one frame       Esc   Tools",Rect2(0,79,650,26),MUTED)
	caption(footer,"●  Origin",Rect2(854,79,108,26),IVORY)
	caption(footer,"●  Chest",Rect2(969,79,110,26),MINT)
	caption(footer,"●  Weapon tip",Rect2(1088,79,144,26),GOLD)


func _background(_index := 0) -> void:
	arena.visible = background.selected > 0
	foreground.visible = arena.visible
	if arena.visible:
		arena.mount(levels[background.selected-1])
		arena.advance_to(0)
	_render()


func _select_unit(_index: int, slot: int) -> void:
	var index := unit_pickers[slot].selected-slot
	var picker := weapon_pickers[slot]
	picker.disabled = index < 0
	flip[slot].disabled = index < 0
	picker.select(0)
	picker.set_item_text(0,"Auto  ·  "+units[index].equipment.title if index >= 0 else "Default")
	_render()


func _clip_changed(_index: int) -> void:
	track.max_value = LENGTHS[clip.selected]-1
	_restart()


func _restart() -> void:
	frame_time = 0
	_set_paused(false)
	_render()


func _set_paused(value: bool) -> void:
	paused = value
	play.text = "Play" if paused else "Pause"


func _play() -> void:
	if paused and frame_time >= track.max_value:
		frame_time = 0
	_set_paused(not paused)
	_render()


func _step(delta: int) -> void:
	_seek(clampf(floor(frame_time)+delta,0,track.max_value))


func _seek(value: float) -> void:
	_set_paused(true)
	frame_time = value
	_render()


func _process(delta: float) -> void:
	if paused:
		return
	frame_time += delta*BattleState.HZ*SPEEDS[speed.selected]
	if frame_time >= track.max_value+1:
		if loop.button_pressed:
			frame_time = fmod(frame_time,track.max_value+1)
		else:
			frame_time = track.max_value
			_set_paused(true)
	_render()


func _render(_index := 0) -> void:
	var tick := floori(frame_time)
	var seconds := float(tick)/BattleState.HZ
	track.set_value_no_signal(tick)
	readout.text = "Frame %d / %d      ·      %.3f s      ·      %d Hz" % [tick+1,int(track.max_value)+1,seconds,BattleState.HZ]
	if arena.visible:
		arena.present(seconds,0)
	var comparing := unit_pickers[1].selected > 0
	for i in 2:
		var actor := actors[i]
		actor.visible = i == 0 or comparing
		if not actor.visible:
			continue
		var unit := units[unit_pickers[i].selected-i]
		actor.profile = unit.appearance
		actor.enemy = unit.primary == null
		var choice := weapon_pickers[i].selected
		actor.weapon = unit.equipment if choice == 0 else weapons[choice-1]
		actor.on_water = arena.visible and arena.level.reflections
		actor.guides = guides.button_pressed
		actor.position = Vector2(340+i*600 if comparing else 640,425)
		var factor := 1.0+zoom.selected*0.5
		actor.scale = Vector2(-factor if flip[i].button_pressed else factor,factor)
		actor.clock = seconds
		actor.walking = clip.selected == Clip.WALK
		actor.stride = seconds*TAU*3
		var attack := clip.selected == Clip.ATTACK
		var hit := clip.selected == Clip.HIT
		var windup := smoothstep(10,24,tick) if attack and tick < 24 else 0.0
		var recovery := 1.0-smoothstep(24,39,tick) if attack and tick >= 24 else 0.0
		var push := 1.0-smoothstep(6,17,tick) if hit and tick >= 6 else 0.0
		actor.combat_pose(recovery,windup,push)
		actor.draw_bow = smoothstep(0,18,tick) if attack and tick < 24 and actor.weapon.shape == WeaponDefinition.Shape.BOW else 0.0
		actor.alive = clip.selected != Clip.DEFEAT or tick < 8
		actor.dissolve = clampf((tick-8)/18.0,0,1)
		var flash := 1.0+.26*(1.0-smoothstep(6,13,tick)) if hit and tick >= 6 else 1.0
		actor.modulate = Color(flash,flash,flash)
		actor.queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_SPACE:
			if not event.echo:
				_play()
		KEY_LEFT, KEY_RIGHT:
			_step(1 if event.keycode == KEY_RIGHT else -1)
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
			return
		_:
			return
	get_viewport().set_input_as_handled()
