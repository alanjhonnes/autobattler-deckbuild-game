@tool
extends RefCounted

const Screen = preload("res://addons/skill_workbench/screen.gd")
const Session = preload("res://addons/skill_workbench/session.gd")
const Frame = preload("res://addons/skill_workbench/preview_frame.gd")
const Probe = Frame.EventPreview
const Cue = SkillVisual.Cue
const Drain = preload("res://content/skills/life_drain.tres")
const Fire = preload("res://content/skills/fireball.tres")
const Diagnostics = Session.Store.Diagnostics

func run(t, exercise_controls := true) -> bool:
	if not _sample(t) or not _scopes(t) or not _round_trip(t): return false
	if exercise_controls and (not _keys(t) or not _controls(t)): return false
	return true

func _sample(t) -> bool:
	var style: SkillVisual = Drain.visual.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	var cue := style.cues[0]
	cue.delay = .25
	cue.source = Cue.Anchor.GRANTER
	cue.visual.impact.components[0].delay = .5
	cue.visual.impact.components[0].duration = .5
	var frame := Frame.new()
	frame.bind(style,Drain,Frame.CUES,-1,0)
	var probe := frame.event_preview
	t.check(probe.audio_cues == [cue] and probe.pulses.size() == 1 and probe.starts[cue].start == 15,"Cue audio is immediate, visual is delayed")
	t.check(frame.length == 75 and probe.pulses[0].profile == cue.visual.impact,"Impact tail includes delay and component lifetime")
	frame.sample(14)
	t.check(frame.contexts.is_empty(),"No early visual")
	frame.sample(15)
	t.check(frame.contexts.size() == 1 and frame.contexts[0].foot == Frame.SOURCE and frame.contexts[0].source == Probe.FEET[3]+Frame.CHEST,"Caster and granter use separate anchors")
	frame.sample(62)
	frame.sample(2)
	t.check(frame.contexts.is_empty() and probe.audio_cues.size() == 1,"Scrubbing does not redispatch")
	cue.replace_default = false
	var other := cue.duplicate() as Cue
	other.anchor = Cue.Anchor.REACTION_OWNER
	other.source = Cue.Anchor.ORIGINAL_TARGET
	other.delay = 0
	style.cues.append(other)
	frame.bind(style,Drain,Frame.CUES,-1,0)
	probe = frame.event_preview
	t.check(probe.pulses.size() == 3 and probe.pulses[1].foot == Probe.FEET[4] and probe.pulses[2].profile == style.impact,"Ordered matching cues layer over default contact")
	t.check(probe.pulses[1].source == Probe.FEET[2]+Frame.CHEST,"Original target source")
	frame.bind(Fire.visual,Fire,-1,-1)
	frame.sample(1)
	t.check(not frame.event_preview and frame.contexts.size() == 1 and not frame.contexts[0].event,"Switching back clears event state")
	var sound := Cue.new()
	sound.audio_family = &"heal"
	style.cues = [sound]
	frame.bind(style,Drain,Frame.CUES,-1,0)
	t.check(frame.event_preview.audio_cues.size() == 1 and frame.event_preview.starts.has(null),"Audio alone does not replace the default visual")
	sound.audio_family = &""
	t.check(Diagnostics.inspect_root(style)[0].path == "$.cues[0]","Path to incomplete cue")
	sound.visual = cue.visual
	sound.delay = -1
	t.check(Diagnostics.inspect_root(style)[0].path == "$.cues[0].delay","Invalid delay identified")
	sound.delay = 0
	style.cues.append(sound)
	t.check(Diagnostics.inspect_root(style)[0].code == "duplicate","Duplicate cue identity blocked")
	style.cues.pop_back()
	for event in Cue.EVENTS:
		sound.event = event
		frame.bind(style,Drain,Frame.CUES,-1,0)
		t.check(sound in frame.event_preview.accepted,"Sample event " + event)
	return true

func _scopes(t) -> bool:
	var style := SkillVisual.new()
	var cue := Cue.new()
	cue.visual = preload("res://content/vfx/recovery.tres")
	style.cues.append(cue)
	var expected := {
		Cue.Scope.EVENT:[0,1,2,3,4,5],
		Cue.Scope.ACTIVATION:[0,5],
		Cue.Scope.RECIPIENT:[0,2,5],
		Cue.Scope.APPLICATION:[0,2,4],
		Cue.Scope.TICK_RECIPIENT:[0,2,3]
	}
	for scope in expected:
		cue.scope = scope
		for variant in Probe.CASES.size():
			var probe := Probe.new()
			probe.build(style,0,variant)
			t.check((cue in probe.accepted) == (variant in expected[scope]),"Scope %d sample %d" % [scope,variant])
			t.check(not probe.starts.has(null),"Suppressed replacement does not leak a default")
	cue.event = BattleEvent.HIT
	cue.conditions = [Cue.Condition.MISSED,Cue.Condition.LANDED]
	var probe := Probe.new()
	probe.build(style,0,0)
	t.check(probe.accepted.is_empty() and probe.pulses.is_empty(),"All conditions are required")
	cue.conditions = [Cue.Condition.REJECTED]
	probe = Probe.new()
	probe.build(style,0,0)
	t.check(probe.pulses.size() == 1 and not probe.sample.applied,"Explicit rejection sample")
	return true

func _round_trip(t) -> bool:
	var path := "res://.godot/phase5-%d-%d.tres" % [OS.get_process_id(),Time.get_ticks_usec()]
	var doc := Session.Document.new(Drain.visual,path)
	var cue: Cue = doc.draft.cues[0]
	var original := cue.visual
	var copy := cue.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as Cue
	copy.conditions = [Cue.Condition.APPLIED,Cue.Condition.BONUS]
	copy.delay = .25
	t.check(doc.insert(doc.draft,&"cues",copy,0) and doc.make_unique(copy,&"visual"),"Insert independent response")
	t.check(doc.make_unique(copy.visual,&"impact"),"Localize cue phase")
	t.check(doc.edit(copy.visual.impact.components[0],&"duration",.75),"Edit nested timing")
	var errors := Session.Store.save([doc])
	t.check(errors.is_empty(),"Save cue and timeline " + str(errors))
	if errors: return false
	var data := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as SkillVisual
	t.check(data.cues[0].conditions == copy.conditions and data.cues[0].delay == .25 and data.cues[0].visual.impact.components[0].duration == .75,"Nested timing and typed conditions survive save")
	t.check(data.cues[1].visual == original and Drain.visual.cues.size() == 1,"Linked sibling and source preserved")
	DirAccess.remove_absolute(path)
	return true

func _drag(timeline, row: int, delta: int, stretch := false, cancel := false) -> void:
	var bar: Rect2 = timeline._bar(row)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = bar.get_center()
	if stretch: mouse.position.x = bar.end.x-1
	timeline._gui_input(mouse)
	var motion := InputEventMouseMotion.new()
	motion.position = mouse.position + Vector2(delta*timeline._step(),0)
	timeline._gui_input(motion)
	mouse.button_index = MOUSE_BUTTON_RIGHT if cancel else MOUSE_BUTTON_LEFT
	mouse.pressed = false
	mouse.position = motion.position
	timeline._gui_input(mouse)

func _keys(t) -> bool:
	var part := RingEffect.new()
	part.gradient = Gradient.new()
	part.curve = Curve.new()
	part.curve.add_point(Vector2.ZERO)
	part.curve.add_point(Vector2.ONE)
	var doc := Session.Document.new(part)
	for field in [&"curve",&"gradient"]:
		var track := preload("res://addons/skill_workbench/key_track.gd").new()
		t.root.add_child(track)
		track.bind(doc.draft.get(field),1.0)
		track.size = Vector2(240,90)
		track.changed.connect(func(value): doc.edit(doc.draft,field,value))
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.double_click = true
		click.position = track._area().get_center()
		track._gui_input(click)
		t.check(track._count() == 3 and is_equal_approx(track._time(1),.5),"Insert normalized key " + field)
		click.double_click = false
		track._gui_input(click)
		var motion := InputEventMouseMotion.new()
		motion.position = click.position+Vector2(23,0)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		track._gui_input(motion)
		var previous: Resource = doc.draft.get(field)
		click.pressed = false
		track._gui_input(click)
		t.check(track._time(1) > .5 and doc.draft.get(field) != previous,"Drag edits private resource")
		t.check(doc.undo() and doc.draft.get(field) == previous and doc.undo(),"Undo drag and insertion separately")
		track.free()
	t.check(part.gradient.get_point_count() == 2 and part.curve.point_count == 2,"Original curve and gradient stay unchanged")
	return true

func _controls(t) -> bool:
	var screen := Screen.new()
	t.root.add_child(screen)
	screen.open_skill(Drain.resource_path)
	screen._toggle_visuals()
	var ui := screen.visuals
	var line := ui.preview.timeline
	line.size = Vector2(560,120)
	ui._select_track(Frame.CUES,0)
	t.check(not line.editable and not ui.preview.frame.event_preview.pulses.is_empty(),"Locked cue previews before editing")
	ui._local()
	screen._render()
	var cue := ui.style.cues[0]
	for menu: OptionButton in ui.find_children("*","OptionButton",true,false):
		for i in menu.item_count:
			var hint := menu.get_popup().get_item_tooltip(i)
			t.check(hint.length() > 12, "Cue and preview dropdown help for " + menu.get_item_text(i))
		if menu.selected >= 0:
			t.check(menu.tooltip_text == menu.get_popup().get_item_tooltip(menu.selected),"Selected cue help matches popup")
	var labels := ui.form.find_children("*","Label",true,false)
	t.check(labels.any(func(label): return label.text.begins_with("Fires")),"Inspector matches projected acceptance")
	_drag(line,0,12)
	screen._render()
	t.check(is_equal_approx(cue.delay,.2) and ui.preview.paused and Drain.visual.cues[0].delay == 0,"Drag cue delay without touching source")
	screen._history(false)
	screen._render()
	t.check(cue.delay == 0,"One drag is one undo step")
	ui.form._condition(cue,Cue.Condition.APPLIED)
	screen._render()
	t.check(cue.conditions == [Cue.Condition.APPLIED],"Typed condition chips")
	ui.form._add(cue)
	screen._render()
	t.check(ui.index == 1 and ui.style.cues[1] != cue,"Duplicate cue and select copy")
	ui.form._move(-1)
	screen._render()
	t.check(ui.style.cues[1] == cue,"Reorder cues")
	ui.form._move(0)
	screen._render()
	t.check(ui.style.cues == [cue],"Remove a single occurrence")
	ui._select_track(Frame.CUES,0)
	ui.form._new_impact(cue)
	screen._render()
	ui._inspect_response()
	screen._render()
	t.check(ui.phase == cue.visual.impact and ui.back.visible,"Open local cue impact")
	ui._add(SparkEffect.new())
	screen._render()
	t.check(cue.visual.impact.components.size() == 2,"Edit cue through the phase palette")
	ui._back()
	screen._render()
	t.check(ui.focus == Frame.CUES and ui.index == 0,"Return to originating cue")
	screen._load(Fire.resource_path)
	t.check(line.tracks[1].start == ui.preview.frame.activation-ui.preview.frame.travel,"Full timeline overlaps cast and flight")
	ui._select_track(2,2)
	ui._local()
	screen._render()
	var part := ui.phase.components[2]
	var before := ui.current.revision
	_drag(line,2,-6,true,true)
	t.check(ui.current.revision == before and part.duration == 0,"Cancel drag keeps inherited duration")
	var duration := ui.preview.frame.contact
	_drag(line,2,-6,true)
	screen._render()
	t.check(BattleState.ticks(part.duration) == duration-6 and ui.current.revision == before+1,"Resize inherited duration to explicit ticks")
	_drag(line,2,9)
	screen._render()
	t.check(BattleState.ticks(part.delay) == 9 and ui.preview.frame.tail == duration+3,"Moving a component adjusts the impact tail")
	line.scrub.emit(3.5)
	t.check(ui.preview.paused and ui.preview.tick == 3.5,"Ruler scrubs fractional ticks")
	screen.free()
	return true
