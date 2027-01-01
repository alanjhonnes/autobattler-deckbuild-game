@tool
extends "fields.gd"

const Cue = SkillVisual.Cue
const Probe = preload("event_preview.gd")
signal choose(index: int)
signal inspect_response
signal sample_case(variant: int)
var session: Session
var profile: SkillVisual
var selected := -1

func display(document: Document, style: SkillVisual, index: int, probe: Probe, variant: int) -> void:
	doc = document
	profile = style
	selected = index
	if index < 0:
		if doc:
			button(self,"+ Add event cue",_add.bind(null))
			button(self,"+ Caster heal",_recovery)
		note("Matching cues run in list order. Select a cue to sample its event. A visual can replace the default impact or play alongside it.")
		return
	var cue := style.cues[index]
	if doc:
		var actions := row()
		button(actions,"↑",_move.bind(-1)).disabled = index == 0
		button(actions,"↓",_move.bind(1)).disabled = index == style.cues.size()-1
		if cue: button(actions,"Copy",_add.bind(cue))
		button(actions,"Remove",_move.bind(0))
		button(actions,"+ Add",_add.bind(null))
	if not cue: return
	var sample := row("Sample")
	picker(sample,Probe.CASES,variant,Options.choices("sample",Probe.CASES),sample_case.emit)
	explain(sample,"Preview this event scenario without changing the cue or gameplay.")
	if probe and probe.sample:
		# The dispatcher runs on a detached projection. Match by occurrence.
		var played := probe.fired(index)
		var audio := PackedStringArray()
		for sound in probe.audio_cues: audio.append(String(sound.audio_family))
		var message := "Fires" if played else "Skipped by scope" if cue.matches(probe.sample) else "Conditions do not match"
		var contacts := "1 contact" if probe.pulses.size() == 1 else "%d contacts" % probe.pulses.size()
		note("%s   ·   %s   ·   %s" % [message,contacts,"No cue audio" if not audio else "Audio at tick 0   " + ", ".join(audio)])
	elif not cue.valid(): note("Choose a visual or audio family and a nonnegative delay.")
	var editable := doc != null and not Graph.external(cue)
	if doc and not editable:
		button(self,"Make cue local",func():
			if doc.make_unique(profile,&"cues",index): refresh.emit()
		)
	var first := get_child_count()
	_choice(cue,&"event","Event",Cue.EVENTS)
	_enum(cue,&"scope","Repeat scope",Cue.Scope)
	_enum(cue,&"anchor","Anchor",Cue.Anchor)
	_enum(cue,&"source","Source",Cue.Anchor)
	_choice(cue,&"audio_family","Audio family",SkillVisual.AUDIO)
	var delay := row("Visual delay (s)")
	if requested == "delay": mark(delay)
	_text(delay,cue.delay,func(value): _write(cue,&"delay",value))
	explain(delay,Help.describe(cue,&"delay"))
	var replace := CheckBox.new()
	replace.tooltip_text = Help.describe(cue,&"replace_default")
	replace.text = "Replace default visual"
	replace.button_pressed = cue.replace_default
	replace.toggled.connect(func(on): _write(cue,&"replace_default",on))
	add_child(replace)
	_visual(cue)
	heading("Conditions   /   All must match")
	var chips := HFlowContainer.new()
	add_child(chips)
	if requested.begins_with("conditions"): mark(chips)
	for id in Cue.Condition.values():
		var chip := button(chips,String(Cue.Condition.find_key(id)).capitalize(),_condition.bind(cue,id))
		chip.tooltip_text = Help.describe(cue,&"conditions")
		chip.toggle_mode = true
		chip.button_pressed = id in cue.conditions
		if chip.button_pressed: chip.modulate = Color("76d7c8")
	note("Missed and rejected events need their matching condition. The sample supplies the selected flags and all roles. Use the Lab to verify actual battle events.")
	if not editable:
		for i in range(first,get_child_count()):
			var control := get_child(i)
			for item in [control] + control.find_children("*","Control",true,false):
				if item is BaseButton: item.disabled = true
				if item is LineEdit: item.editable = false

func _choice(cue: Cue, property: StringName, label: String, values: Array) -> void:
	var labels := values.map(func(id): return String(id).capitalize() if id else "None")
	var box := row(label)
	if requested == property: mark(box)
	picker(box,labels,values.find(cue.get(property)),Options.property(cue,property,labels,values),func(i): _write(cue,property,values[i]))
	explain(box,Help.describe(cue,property))

func _enum(cue: Cue, property: StringName, label: String, options: Dictionary) -> void:
	var labels := options.keys().map(func(id): return String(id).capitalize())
	var box := row(label)
	if requested == property: mark(box)
	picker(box,labels,options.values().find(cue.get(property)),Options.property(cue,property,labels,options.values()),func(i): _write(cue,property,options.values()[i]))
	explain(box,Help.describe(cue,property))

func _condition(cue: Cue, id: int) -> void:
	var values := cue.conditions.duplicate()
	if id in values: values.erase(id)
	else: values.append(id)
	_write(cue,&"conditions",values)

func _visual(cue: Cue) -> void:
	var paths := []
	var labels := ["Link existing…"]
	for folder in ["vfx","visuals"]:
		var base: String = "res://content/" + folder + "/"
		for file in DirAccess.get_files_at(base):
			if not file.ends_with(".tres") or base + file == profile.resource_path: continue
			var data := ResourceLoader.load(base+file)
			if not data is SkillVisual: continue
			paths.append(base+file)
			labels.append(folder + "   /   " + file.get_basename().capitalize())
	var box := row()
	if requested == "visual": mark(box)
	button(box,"New impact",_new_impact.bind(cue))
	picker(box,labels,0,Options.links(paths),func(i):
		if i: _write(cue,&"visual",load(paths[i-1]))
	)
	explain(box,Help.describe(cue,&"visual"))
	if not cue.visual: return
	button(box,"Unlink",_write.bind(cue,&"visual",null))
	if Graph.external(cue.visual):
		note(cue.visual.resource_path)
		button(self,"Copy response locally",func():
			var source := session.resolve(cue.visual)
			if doc.edit(cue,&"visual",source.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)): refresh.emit()
		)
	else:
		var shade := row("Impact tint")
		var color := ColorPickerButton.new()
		color.color = cue.visual.tint
		color.size_flags_horizontal = SIZE_EXPAND_FILL
		color.popup_closed.connect(func(): _write(cue.visual,&"tint",color.color))
		shade.add_child(color)
		explain(shade,Help.describe(cue.visual,&"tint"))
		button(self,"Edit response components",inspect_response.emit)
	if not cue.visual.impact: note("No impact phase. Battle playback uses the event fallback.")

func _new_impact(cue: Cue) -> void:
	_write(cue,&"visual",_ring())

func _ring() -> SkillVisual:
	var visual := SkillVisual.new()
	visual.impact = VisualPhase.new()
	var ring := RingEffect.new()
	ring.key = &"ring"
	visual.impact.components.append(ring)
	return visual

func _recovery() -> void:
	var cue := Cue.new()
	cue.anchor = Cue.Anchor.CASTER
	cue.audio_family = &"heal"
	cue.visual = load("res://content/vfx/recovery.tres")
	_add(cue)

func _add(source: Cue) -> void:
	var cue := Cue.new()
	if source: cue = source.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	else:
		cue.event = BattleEvent.HIT
		cue.visual = _ring()
		cue.replace_default = false
	var at := selected+1 if selected >= 0 else profile.cues.size()
	if doc.insert(profile,&"cues",cue,at): choose.emit(at)

func _move(delta: int) -> void:
	var cues := profile.cues.duplicate()
	var cue := cues.pop_at(selected) as Cue
	if delta: cues.insert(selected+delta,cue)
	if doc.edit(profile,&"cues",cues): choose.emit(selected+delta if delta else -1)
