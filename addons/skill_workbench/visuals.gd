@tool
extends HSplitContainer

const Session = preload("session.gd")
const Doc = Session.Document
const Graph = Session.Graph
const Fields = preload("fields.gd")
const Preview = preload("preview.gd")
const CueFields = preload("cue_fields.gd")
const CUES = Preview.Frame.CUES
const CONTACT = VisualEffectContext.Phase.CONTACT
const SLOTS = Preview.Frame.SLOTS
const LABELS := ["Casting", "Flight", "Impact", "Persistent"]
const FOLDERS := ["cast", "flight", "impact", "aura"]
const Emblem = preload("res://combat/view/vfx/emblem_component.gd")
const ACCENT := Color("76d7c8")
signal refresh
signal notice(text: String)
signal selected(doc: Doc)
signal confirm(title: String, message: String, action: Callable, verb: String)

var session: Session
var scripts: Array
var target: Doc
var field := &"visual"
var style: SkillVisual
var root_style: SkillVisual
var response := -1
var back: Button
var phase: VisualPhase
var focus := -1
var index := -1
var current: Doc
var scale_factor := 1.0
var rebuilding := false
var picker := OptionButton.new()
var tree := Tree.new()
var preview := Preview.new()
var scroll := ScrollContainer.new()
var form: Fields
var requested := ""

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 194 * scale_factor
	add_child(left)
	picker.tooltip_text = "Choose the skill, status or empowerment whose visuals you want to inspect."
	picker.fit_to_longest_item = false
	picker.item_selected.connect(_target)
	left.add_child(picker)
	back = Fields.button(left,"‹ Back to event cue",_back)
	back.hide()
	tree.hide_root = true
	tree.size_flags_vertical = SIZE_EXPAND_FILL
	tree.item_selected.connect(_select)
	left.add_child(tree)
	var work := HSplitContainer.new()
	work.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(work)
	preview.size_flags_horizontal = SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 1.25
	preview.custom_minimum_size.x = 260 * scale_factor
	work.add_child(preview)
	scroll.custom_minimum_size.x = 320 * scale_factor
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	work.add_child(scroll)
	preview.launch.connect(_launch)
	preview.timeline.unit = scale_factor
	preview.timeline.select_track.connect(_select_track)
	preview.timeline.retime.connect(_retime)

func _target(i: int) -> void:
	var choice: Array = picker.get_item_metadata(i)
	target = choice[0]
	field = choice[1]
	response = -1
	preview.variant = 0
	focus = -1
	index = -1
	refresh.emit()

func _option(label: String, doc: Doc, property: StringName) -> void:
	var i := picker.item_count
	picker.add_item(label)
	picker.set_item_metadata(i,[doc,property])
	picker.get_popup().set_item_tooltip(i,"Inspect " + label + " in the visual editor.\n" + doc.path)
	if target == doc and property == field: picker.select(i)

func render(active: Session, components: Array) -> void:
	var docs := active.documents()
	if session != active or target not in docs:
		session = active
		target = session.primary()
		field = &"visual"
		focus = -1
		index = -1
		preview.tick = 0
		preview.variant = 0
		response = -1
	scripts = components
	picker.clear()
	if session.skill: _option("Skill visual",session.skill,&"visual")
	for doc in docs:
		if not doc.draft is StatusDefinition: continue
		_option(doc.draft.title + " • Status",doc,&"visual")
		if doc.draft is EmpowermentDefinition: _option(doc.draft.title + " • Empowered",doc,&"empowered_visual")
	Fields.Options.update(picker)
	root_style = _resolve(target.draft.get(field))
	style = root_style
	if response >= 0:
		var cue := style.cues[response] if style and response < style.cues.size() else null
		if cue and cue.visual and not Graph.external(cue.visual) and _document(style,target):
			style = cue.visual
		else:
			focus = CUES
			index = response
			response = -1
	back.visible = response >= 0
	if not style: focus = -1
	if focus == -1 or (focus == CUES and index >= style.cues.size()): index = -1
	rebuilding = true
	tree.clear()
	var root := tree.create_item()
	var choice := _row(root,"Full profile",-1) if response < 0 else null
	if style:
		for i in SLOTS.size():
			if response >= 0 and i != CONTACT: continue
			var data: VisualPhase = _resolve(style.get(SLOTS[i]))
			var item := _row(root,LABELS[i] + ("   +" if not data else ""),i)
			if focus == i:
				choice = item
				if not data or index >= data.components.size(): index = -1
			if not data: continue
			item.set_tooltip_text(0,Fields.Help.describe(style,SLOTS[i]) + "\n" + (data.resource_path if Graph.external(data) else "Local phase"))
			for j in data.components.size():
				var part := data.components[j]
				var label := String(part.key).capitalize() if part and part.key else _name(part.get_script()) if part else "Missing"
				var child := _row(item,"%d   %s" % [j+1,label],i,j)
				if i == focus and j == index: choice = child
		if response < 0:
			var group := _row(root,"Event cues   " + str(style.cues.size()),CUES)
			if focus == CUES: choice = group
			for j in style.cues.size():
				var cue := style.cues[j]
				var label := String(cue.event).capitalize() if cue else "Missing"
				var child := _row(group,"%d   %s" % [j+1,label],CUES,j)
				if focus == CUES and index == j: choice = child
	choice.select(0)
	tree.scroll_to_item(choice)
	rebuilding = false
	_inspect(true)

func _row(parent: TreeItem, label: String, i: int, j := -1) -> TreeItem:
	var item := tree.create_item(parent)
	item.set_text(0,label)
	item.set_metadata(0,[i,j])
	if j < 0:
		item.set_custom_color(0,ACCENT)
		if i == CUES: item.set_tooltip_text(0,Fields.Help.describe(style,&"cues"))
		elif i >= 0: item.set_tooltip_text(0,Fields.Help.describe(style,SLOTS[i]))
		else: item.set_tooltip_text(0,"Select the visual profile to edit its appearance, sound and linked phases.")
	return item

func _select() -> void:
	if rebuilding or not tree.get_selected(): return
	var path: Array = tree.get_selected().get_metadata(0)
	if path[0] != focus or path[1] != index: preview.variant = 0
	focus = path[0]
	index = path[1]
	_inspect(false)

func _select_track(section: int, occurrence: int) -> void:
	for row in tree.get_root().get_children():
		if row.get_metadata(0)[0] != section: continue
		var item: TreeItem = row if occurrence < 0 else row.get_child(occurrence)
		if item:
			row.collapsed = false
			item.select(0)
			tree.scroll_to_item(item)
		return

func _retime(occurrence: int, property: StringName, ticks: int) -> void:
	if not preview.timeline.editable: return
	var data: Resource = style.cues[occurrence] if focus == CUES else phase.components[occurrence]
	if not data or Graph.external(data):
		notice.emit("Make this occurrence local to change its timing.")
		return
	if current.edit(data,property,float(ticks)/BattleState.HZ):
		index = occurrence
		preview._pause(true)
		refresh.emit()

func _cue_selected(at: int) -> void:
	index = at
	preview.variant = 0
	refresh.emit()

func _inspect_response() -> void:
	response = index
	focus = CONTACT
	index = -1
	refresh.emit()

func _back() -> void:
	focus = CUES
	index = response
	response = -1
	refresh.emit()

func _resolve(data: Resource) -> Resource:
	return session.resolve(data)

func _document(data: Resource, parent: Doc) -> Doc:
	if data and Graph.external(data): return session.visuals.get(data.resource_path)
	return parent

func _inspect(keep_scroll: bool) -> void:
	var y := scroll.scroll_vertical if keep_scroll else 0
	if form:
		scroll.remove_child(form)
		form.queue_free()
	form = CueFields.new() if focus == CUES else Fields.new()
	form.requested = requested
	requested = ""
	form.scale_factor = scale_factor
	form.size_flags_horizontal = SIZE_EXPAND_FILL
	form.refresh.connect(refresh.emit)
	form.notice.connect(notice.emit)
	scroll.add_child(form)
	scroll.set_deferred("scroll_vertical",y)
	var profile_doc := _document(root_style,target)
	phase = _resolve(style.get(SLOTS[focus])) if focus >= 0 else null
	var file := _document(phase,profile_doc)
	current = file if file else profile_doc if profile_doc else target
	selected.emit(current)
	var snapshot: SkillVisual = Session.Store.project(style,session.documents()) if style else null
	preview.bind(snapshot,session.skill.draft if session.skill else SkillDefinition.new(),focus,index,file != null)
	preview.lab.visible = session.skill != null
	if focus == CUES:
		form.heading("Event cues" if index < 0 else "Cue %d" % (index+1))
		_locked(style,profile_doc)
		var cues := form as CueFields
		cues.session = session
		cues.choose.connect(_cue_selected)
		cues.inspect_response.connect(_inspect_response)
		cues.sample_case.connect(func(i): preview.variant = i; refresh.emit())
		cues.display(profile_doc,style,index,preview.frame.event_preview,preview.variant)
		return
	if focus < 0:
		form.heading("Visual profile")
		_link_options(target,target.draft,field,"visuals",SkillVisual.new)
		if not style: return
		if _locked(style,profile_doc):
			_read_only(style)
			return
		form.note("Select Event cues to edit triggers and sample their responses.")
		form.show_node(profile_doc,style,{})
		return
	form.heading(LABELS[focus] + ("  /  " + _name(phase.components[index].get_script()) if index >= 0 and phase.components[index] else ""))
	if index < 0:
		if profile_doc:
			_link_options(profile_doc,style,SLOTS[focus],"vfx/" + FOLDERS[focus],_starter)
		else:
			form.note("To replace this phase, edit the profile or make it local.")
			if not phase: _locked(style,null)
	if not phase: return
	if _locked(phase,file):
		_read_only(phase if index < 0 else phase.components[index])
		return
	if index < 0:
		_palette()
		form.show_node(file,phase,{})
	else:
		_component(file)

func _read_only(data: Resource) -> void:
	if not data: return
	var controls := Fields.new()
	controls.scale_factor = scale_factor
	controls.read_only = true
	controls.requested = form.requested
	form.add_child(controls)
	controls.show_node(target,data,{})
	form.highlighted = controls.highlighted
	for child in controls.find_children("*","BaseButton",true,false): child.disabled = true
	for child in controls.find_children("*","LineEdit",true,false): child.editable = false

func _locked(data: Resource, doc: Doc) -> bool:
	if not doc:
		var link := data if Graph.external(data) else style
		form.note("Shared file   " + link.resource_path)
		Fields.button(form,"Make local copy",_local)
		Fields.button(form,"Edit shared file…",confirm.emit.bind("Edit shared file?",link.resource_path + "\nSaving affects every user of this file.",_open.bind(link),"Open shared file"))
		return true
	form.note(("Shared edits   " if doc != target else "Local to   ") + doc.path)
	if doc != target: Fields.button(form,"Make local copy",_local)
	return false

func _open(link: Resource) -> void:
	if session.open_visual(link): refresh.emit()
	else: notice.emit("Unable to open " + link.resource_path)

# Copy only the selected branch, preserving all other phase and cue links.
func _local() -> void:
	if response >= 0:
		var owner := _document(root_style,target)
		if owner and phase:
			var local := phase.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			if owner == target:
				if owner.edit(style,&"impact",local): refresh.emit()
			else:
				var profile: SkillVisual = root_style.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
				profile.cues[response].visual.impact = local
				if target.edit(target.draft,field,profile): refresh.emit()
		return
	var copy: SkillVisual = style.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	if phase: copy.set(SLOTS[focus],phase.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))
	if target.edit(target.draft,field,copy): refresh.emit()

func _link_options(doc: Doc, node: Resource, property: StringName, folder: String, factory: Callable) -> void:
	var box := form.row()
	Fields.button(box,"New",func(): _replace(doc,node,property,factory.call()))
	var base := "res://content/" + folder + "/"
	var files := DirAccess.get_files_at(base)
	var options := ["Link existing…"]
	var paths := []
	for file in files:
		if file.ends_with(".tres"):
			paths.append(base+file)
			options.append(file.get_basename().capitalize())
	Fields.picker(box,options,0,Fields.Options.links(paths),func(i):
		if i:
			var data := ResourceLoader.load(paths[i-1],"",ResourceLoader.CACHE_MODE_IGNORE)
			if data: _replace(doc,node,property,data)
	)
	Fields.explain(box,Fields.Help.describe(node,property))
	if node.get(property): Fields.button(box,"Unlink",_replace.bind(doc,node,property,null))

func _replace(doc: Doc, node: Resource, property: StringName, value: Resource) -> void:
	var ok := doc.insert(node,property,value) if node is SkillVisual and value else doc.edit(node,property,value)
	if ok: refresh.emit()

func _starter() -> VisualPhase:
	var data := ProjectileProfile.new() if focus == VisualEffectContext.Phase.FLIGHT else VisualPhase.new()
	if data is ProjectileProfile:
		data.seconds = .45
		data.components.append(ProjectileBodyEffect.new())
		data.components[0].key = &"body"
	else:
		data.components.append(RingEffect.new())
		data.components[0].key = &"ring"
	return data

func _name(script: Script) -> String:
	return script.resource_path.get_file().get_basename().trim_suffix("_effect").capitalize()

func _palette() -> void:
	var slot: Session.Document.Slots = Session.Document.Slots.for_owner(phase)[0]
	var names := ["+ Add component…"]
	var choices := []
	for script: Script in scripts:
		if slot.accepts(phase,script.new()):
			choices.append(script)
			names.append(_name(script))
	var hints := ["Add a visual component compatible with the selected phase."]
	for script: Script in choices:
		hints.append(Fields.Options.lookup("component",script.resource_path.get_file().get_basename().trim_suffix("_effect")))
	Fields.picker(form,names,0,hints,func(i):
		if i: _add(choices[i-1].new())
	)

func _component(file: Doc) -> void:
	var part := phase.components[index]
	var box := form.row()
	Fields.button(box,"↑",_move.bind(-1)).disabled = index == 0
	Fields.button(box,"↓",_move.bind(1)).disabled = index == phase.components.size()-1
	if part:
		Fields.button(box,"Copy",func(): _add(part.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)))
		Fields.button(box,"Unique",func():
			if file.make_unique(phase,&"components",index): refresh.emit()
		)
	Fields.button(box,"Remove",_move.bind(0))
	if part and not Graph.external(part):
		form.show_node(file,part,{})
	elif part: form.note("Choose Unique to edit this external component locally.")

func _add(part: VisualComponent) -> void:
	var base := String(part.key) if part.key else _name(part.get_script()).to_snake_case()
	var number := 1
	part.key = base
	while phase.components.any(func(other): return other and other.key == part.key):
		number += 1
		part.key = base + "_" + str(number)
	if part is Emblem and not part.symbol: part.symbol = Emblem.Art.PATHS.keys()[0]
	var at := index+1 if index >= 0 else phase.components.size()
	if current.insert(phase,&"components",part,at):
		index = at
		refresh.emit()

func _move(delta: int) -> void:
	var items := phase.components.duplicate()
	var part := items.pop_at(index) as VisualComponent
	if delta: items.insert(index+delta,part)
	if current.edit(phase,&"components",items):
		index = index+delta if delta else -1
		refresh.emit()

func _launch() -> void:
	var path := "res://.godot/vfx-preview-%d-%d.tres" % [OS.get_process_id(),Time.get_ticks_usec()]
	var result := session.snapshot(path)
	if result:
		notice.emit(result)
		return
	var args := PackedStringArray(["--path",ProjectSettings.globalize_path("res://"),"--script","res://tools/preview_vfx.gd","--",path])
	if OS.create_process(OS.get_executable_path(),args) == -1:
		DirAccess.remove_absolute(path)
		notice.emit("Could not start the VFX Lab.")
	else: notice.emit("Lab opened with a snapshot. Reopen it after further edits.")
