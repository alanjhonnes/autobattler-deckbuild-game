@tool
extends Control

## Times are integral battle ticks. A drag produces a single document edit on
## release and never writes the preview's projected resources.
const Frame = preload("preview_frame.gd")
const NAMES := ["Casting","Flight","Impact","Persistent"]
const COLORS := [Color("7dcada"), Color("b8a4f2"), Color("f3b078"), Color("78d7b3")]
const ACTIVE := Color("86ead2")
const INK := Color("111b2b")
const VISIBLE_ROWS := 4
signal scrub(tick: float)
signal select_track(phase: int, index: int)
signal retime(index: int, field: StringName, ticks: int)
var tracks: Array[Dictionary] = []
var extent := 1
var limit := 1
var cursor := 0.0
var selected := -1
var focus := -1
var editable := false
var first := 0
var unit := 1.0
var drag := -1
var resize := false
var scrubbing := false
var origin := 0.0
var shift := 0

func _ready() -> void:
	clip_contents = true
	focus_mode = FOCUS_CLICK
	visibility_changed.connect(_cancel)

func bind(frame: Frame, index: int, unlocked: bool) -> void:
	_cancel()
	tracks.clear()
	if focus != frame.focus: first = 0
	focus = frame.focus
	selected = index
	editable = unlocked
	limit = frame.length
	extent = maxi(1,limit)
	var style := frame.style
	if style and frame.event_preview:
		var probe := frame.event_preview
		for i in style.cues.size():
			var cue := style.cues[i]
			if not cue: continue
			var p: VisualEffectContext = probe.starts.get(cue)
			var delay := BattleState.ticks(cue.delay) if cue.visual and is_finite(cue.delay) else 0
			var track := _track("%d  %s" % [i+1,String(cue.event).capitalize()],i,delay,p.lifetime if p else 1,COLORS[2])
			track.muted = not cue in probe.accepted
			track.sound = not cue.audio_family.is_empty()
			track.move = editable and cue.visual != null
		if probe.starts.has(null):
			var fallback: VisualEffectContext = probe.starts[null]
			_track("Default",-1,0,fallback.lifetime,Color("7598be"))
	elif style and limit and focus >= 0:
		var phase: VisualPhase = style.get(Frame.SLOTS[focus])
		var base: int = [frame.activation,frame.travel,frame.contact,frame.period][focus]
		for i in phase.components.size():
			var part := phase.components[i]
			var duration := BattleState.ticks(part.duration) if part.duration else base
			var name_text := String(part.key).capitalize() if part.key else "Part %d" % (i+1)
			var track := _track(name_text,i,BattleState.ticks(part.delay),duration,COLORS[focus])
			track.move = editable
			track.stretch = editable
	elif style and limit:
		if style.casting: _track(NAMES[0],0,0,frame.activation,COLORS[0])
		if style.projectile: _track(NAMES[1],1,frame.activation-frame.travel,frame.travel,COLORS[1])
		if style.impact: _track(NAMES[2],2,frame.activation,frame.tail,COLORS[2])
		if style.persistent: _track(NAMES[3],3,frame.activation,style.persistent.lifetime(frame.period),COLORS[3])
	first = clampi(first,0,maxi(0,tracks.size()-VISIBLE_ROWS))
	for i in tracks.size():
		if selected >= 0 and tracks[i].index == selected:
			first = clampi(first,maxi(0,i-VISIBLE_ROWS+1),i)
	visible = not tracks.is_empty()
	custom_minimum_size.y = unit * (25 + 21 * mini(VISIBLE_ROWS,tracks.size()))
	queue_redraw()

func _track(label: String, index: int, start: int, duration: int, color: Color) -> Dictionary:
	var track := {"label":label,"index":index,"start":start,"duration":duration,"color":color,
		"move":false,"stretch":false,"muted":false,"sound":false}
	tracks.append(track)
	extent = maxi(extent,start+duration)
	return track

func _left() -> float:
	return minf(size.x*.35,114*unit)

func _step() -> float:
	return maxf(1,size.x-_left()-10*unit)/extent

func _bar(i: int) -> Rect2:
	var track := tracks[i]
	var delta := shift if i == drag else 0
	var start: int = track.start + (delta if not resize else 0)
	var span: int = track.duration + (delta if resize else 0)
	return Rect2(_left()+start*_step(),unit*(27+21*(i-first)),maxf(5*unit,span*_step()),15*unit)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var font := get_theme_default_font()
	var fs := roundi(12*unit)
	var origin_x := _left()
	var columns := clampi(int((size.x-origin_x)/(55*unit)),1,mini(6,extent))
	var caption := "Ticks" if tracks.size() <= VISIBLE_ROWS else "%d–%d / %d  ↕" % [first+1,first+VISIBLE_ROWS,tracks.size()]
	draw_string(font,Vector2(6,16)*unit,caption,HORIZONTAL_ALIGNMENT_LEFT,origin_x-6,fs,ACTIVE)
	for i in columns+1:
		var tick := roundi(float(i)*extent/columns)
		var x := origin_x + tick*_step()
		draw_line(Vector2(x,20*unit),Vector2(x,size.y),Color("2b3c52"))
		var w := font.get_string_size(str(tick),HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		draw_string(font,Vector2(minf(x-w*.5,size.x-w-3),16*unit),str(tick),HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("adbed1"))
	for i in range(first,mini(first+VISIBLE_ROWS,tracks.size())):
		var track := tracks[i]
		var bar := _bar(i)
		var active: bool = selected >= 0 and selected == track.index
		if active: draw_rect(Rect2(0,bar.position.y-2*unit,size.x,19*unit),Color("243853"))
		var color: Color = track.color
		if track.muted: color = Color("526177")
		draw_string(font,Vector2(6*unit,bar.end.y-3*unit),track.label,HORIZONTAL_ALIGNMENT_LEFT,origin_x-10*unit,fs,ACTIVE if active else Color("c5cede"))
		draw_rect(bar,color)
		if track.stretch: draw_rect(Rect2(bar.end.x-4*unit,bar.position.y+2*unit,2*unit,11*unit),INK)
		if track.sound: draw_circle(Vector2(origin_x,bar.get_center().y),4*unit,Color("ffe490"))
		if bar.size.x > 46*unit and not track.muted:
			var start := roundi((bar.position.x-origin_x)/_step())
			var span: int = track.duration + (shift if i == drag and resize else 0)
			draw_string(font,bar.position+Vector2(4,12)*unit,"%d–%d" % [start,start+span],HORIZONTAL_ALIGNMENT_LEFT,bar.size.x-9*unit,fs,INK)
	if extent > limit:
		var cut := origin_x + limit*_step()
		draw_rect(Rect2(cut,20*unit,size.x-cut,size.y),Color(0,0,0,.43))
	var head := origin_x + cursor*_step()
	draw_line(Vector2(head,19*unit),Vector2(head,size.y),Color.WHITE,1.5*unit)
	draw_circle(Vector2(head,21*unit),3*unit,Color.WHITE)

func _get_tooltip(at: Vector2) -> String:
	var i := first + floori((at.y/unit-24)/21)
	if at.y < 24*unit or i >= tracks.size(): return "Drag to scrub. Wheel scrolls tracks. Shaded time is outside playback."
	var track := tracks[i]
	var hint := "%s   •   %d to %d ticks" % [track.label,track.start,track.start+track.duration]
	if track.muted: hint += "\nInactive for this sample."
	if track.sound: hint += "\nAudio requested at tick 0 when accepted."
	if track.move: hint += "\nDrag to change delay." + (" Drag right edge for duration." if track.stretch else "")
	return hint

func _cancel() -> void:
	drag = -1
	shift = 0
	resize = false
	scrubbing = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_cancel()
		accept_event()
		return
	if event is InputEventMouseMotion:
		if scrubbing: scrub.emit((event.position.x-_left())/_step())
		elif drag >= 0:
			var track := tracks[drag]
			var delta := roundi((event.position.x-origin)/_step())
			shift = maxi(1-track.duration if resize else -track.start,delta)
			queue_redraw()
		return
	if not event is InputEventMouseButton: return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		first = clampi(first+(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1),0,maxi(0,tracks.size()-VISIBLE_ROWS))
		queue_redraw()
		return
	if event.button_index != MOUSE_BUTTON_LEFT: return
	accept_event()
	if not event.pressed:
		if drag >= 0:
			var track := tracks[drag]
			if shift: retime.emit(track.index,&"duration" if resize else &"delay",(track.duration if resize else track.start)+shift)
			else: select_track.emit(focus,track.index)
		_cancel()
		return
	var i := first + floori((event.position.y/unit-24)/21)
	if event.position.y >= 24*unit and i < tracks.size():
		var track := tracks[i]
		if track.index >= 0:
			var bar := _bar(i)
			if track.move and bar.has_point(event.position):
				drag = i
				origin = event.position.x
				resize = track.stretch and origin > bar.end.x-minf(8*unit,bar.size.x*.4)
				return
			if event.position.x < _left() or bar.has_point(event.position):
				select_track.emit(track.index if focus == -1 else focus,-1 if focus == -1 else track.index)
				return
	scrubbing = true
	scrub.emit((event.position.x-_left())/_step())
