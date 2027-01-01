@tool
extends VBoxContainer

const Fields = preload("fields.gd")
const Frame = preload("preview_frame.gd")
const Canvas = preload("res://combat/view/effect_canvas.gd")
const SPEEDS := [0.1,0.25,0.5,1.0,2.0]
signal launch
var frame := Frame.new()
var canvas := Canvas.new()
var stage := ColorRect.new()
var readout := Label.new()
var timeline := preload("timeline.gd").new()
var variant := 0
var solo := CheckBox.new()
var loop := CheckBox.new()
var play: Button
var lab: Button
var tick := 0.0
var speed := 1.0
var paused := false
var selected := -1

func _ready() -> void:
	var header := HBoxContainer.new()
	add_child(header)
	readout.size_flags_horizontal = SIZE_EXPAND_FILL
	readout.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	readout.modulate = Color("76d7c8")
	header.add_child(readout)
	lab = Fields.button(header,"Open VFX Lab",launch.emit)
	lab.tooltip_text = "Run this draft in a separate game window with battle visuals and audio."
	stage.color = Color("101928")
	stage.tooltip_text = "Silent reference actors. Use the Lab for battle timing, weapon overrides and audio."
	stage.clip_contents = true
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(stage)
	stage.add_child(canvas)
	canvas.runtime = frame.runtime
	canvas.draw.connect(_paint)
	stage.resized.connect(_fit)
	timeline.scrub.connect(func(v): _pause(true); seek(v))
	add_child(timeline)
	var buttons := HFlowContainer.new()
	add_child(buttons)
	play = Fields.button(buttons,"Pause",_toggle)
	Fields.button(buttons,"Restart",func(): seek(0); _pause(false))
	Fields.button(buttons,"+1 tick",func(): _pause(true); seek(floorf(tick)+1))
	var rates := ["0.1×","0.25×","0.5×","1×","2×"]
	var hints := rates.map(func(rate): return "Preview at %s speed without changing the saved timing." % rate)
	Fields.picker(buttons,rates,3,hints,func(i): speed = SPEEDS[i])
	loop.tooltip_text = "Restart the preview automatically when it reaches the end."
	loop.text = "Loop"
	loop.button_pressed = true
	buttons.add_child(loop)
	solo.text = "Solo"
	solo.tooltip_text = "Only draw the selected component."
	solo.toggled.connect(_isolate)
	buttons.add_child(solo)
	visibility_changed.connect(_update_clock)
	_update_clock()

func _fit() -> void:
	var factor := minf(stage.size.x/630,stage.size.y/365)
	canvas.scale = Vector2.ONE*factor
	canvas.position = stage.size/2 - Vector2(315,333)*factor

func _isolate(enabled: bool) -> void:
	frame.runtime.solo = null
	if enabled and frame.style and frame.length and selected >= 0:
		frame.runtime.solo = frame.style.get(Frame.SLOTS[frame.focus]).components[selected]
	seek(tick)

func bind(style: SkillVisual, skill: SkillDefinition, phase: int, index: int, unlocked := false) -> void:
	var reset := phase != frame.focus or not frame.length
	selected = index if phase >= 0 else -1
	solo.disabled = selected < 0
	if solo.disabled: solo.set_pressed_no_signal(false)
	frame.bind(style,skill,phase,selected if solo.button_pressed else -1,index,variant)
	timeline.bind(frame,index,unlocked)
	seek(0 if reset else tick)
	_update_clock()

func _update_clock() -> void:
	set_process(is_visible_in_tree() and not paused and frame.length > 0)

func _pause(value: bool) -> void:
	paused = value
	play.text = "Play" if paused else "Pause"
	_update_clock()

func _toggle() -> void:
	if paused and tick >= frame.length-1: seek(0)
	_pause(not paused)

func _process(delta: float) -> void:
	var next := tick + delta*speed*BattleState.HZ
	if next >= frame.length:
		if loop.button_pressed: next = fposmod(next,frame.length)
		else:
			next = frame.length-1
			_pause(true)
	seek(next)

func seek(value: float) -> void:
	# Preserve fractions of the final tick so slow playback can wrap.
	tick = clampf(value,0,maxf(0,frame.length-.001))
	timeline.cursor = tick
	timeline.queue_redraw()
	frame.sample(tick)
	readout.text = "Tick %d / %d   ·   %.2f s" % [tick,frame.length,tick/BattleState.HZ] if frame.length else "No playable phase"
	canvas.queue_redraw()

func _paint() -> void:
	for i in range(-5,6):
		var center := Vector2(315,400)
		canvas.draw_line(center+Vector2(i*80-80,-160),center+Vector2(i*80+80,160),Color("203047"),1)
		canvas.draw_line(center+Vector2(-430,i*32),center+Vector2(430,i*32),Color("203047"),1)
	for ctx in frame.contexts: canvas.paint(ctx,VisualComponent.Layer.GROUND)
	_marker(Frame.SOURCE,Color("6ed4c7"),1)
	_marker(Frame.TARGET,Color("e2ac87"),-1)
	if frame.event_preview:
		var seen := {}
		for ctx in frame.contexts:
			for foot in [ctx.foot,ctx.source-Frame.CHEST]:
				if foot in [Frame.SOURCE,Frame.TARGET] or seen.has(foot): continue
				seen[foot] = true
				_marker(foot,Color("afa3e2"),1 if foot.x < 315 else -1)
	for i in frame.runtime.lit:
		var lamp := frame.runtime.lamps[i]
		canvas.glow(lamp.point,lamp.radius,lamp.tint,minf(.7,lamp.energy*.45))
	for ctx in frame.contexts:
		if ctx.event and ctx.event.kind == BattleEvent.DEFEAT:
			canvas.defeat(ctx.point,ctx.age)
			continue
		canvas.paint(ctx,VisualComponent.Layer.FOREGROUND)
		if ctx.event and ctx.event.blocked and not frame.runtime.solo:
			canvas._shield(ctx.point-Vector2(49,0),24,canvas.GOLD,1-smoothstep(.42,1,ctx.age))

func _marker(foot: Vector2, shade: Color, facing: int) -> void:
	canvas._ring(foot,32,Color(shade,.6),2,.28)
	var torso := foot+Frame.CHEST
	canvas.draw_line(foot-Vector2(10,0),torso,Color("36485f"),13,true)
	canvas.draw_line(foot+Vector2(10,0),torso,Color("36485f"),13,true)
	canvas.draw_circle(torso,19,Color("36485f"))
	canvas.draw_circle(torso-Vector2(0,26),13,shade)
	var grip := foot+Vector2(22*facing,-44)
	canvas.draw_line(torso,grip,shade,8,true)
	canvas.draw_line(grip,grip+Vector2(38*facing,-44),Color("afbed2"),4,true)
	canvas.star(torso,9,shade)
