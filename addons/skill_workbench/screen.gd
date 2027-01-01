@tool
extends VBoxContainer

const Session = preload("session.gd")
const Impact = preload("res://tools/workbench/status_impact.gd")
const Route = preload("issue_route.gd")
const Visuals = preload("visuals.gd")
const Fields = preload("fields.gd")
const Doc = Session.Document
const Registration = Session.Store.Registration
const Slots = Doc.Slots
const Types = Session.Types
const Graph = Session.Graph
const ACCENT := Color("76d7c8")
const TIMELINE_HINT := "Drag the ruler to scrub, a bar to move it or its right edge to resize a component. Audio plays in the Lab."
signal saved(paths: PackedStringArray)
var session: Session
var catalog: ContentCatalog
var assets := {}
var library: Array[Dictionary] = []
var registered := {}
var status_library: Array[Dictionary] = []
var references := {}
var preview_ranks := {}
var origins := {}
var library_mode: OptionButton
var create_button: Button
var commands := HBoxContainer.new()
var search := LineEdit.new()
var list := ItemList.new()
var outline := Tree.new()
var details := ScrollContainer.new()
var feedback := Label.new()
var summary := RichTextLabel.new()
var review_links := []
var requested := ""
var title := Label.new()
var actions := HFlowContainer.new()
var records := {}
var chosen := "Skill"
var current_doc: Doc
var form: Fields
var open_fields := {}
var rebuilding := false
var pending := false
var scale_factor := 1.0
var available := {}
var split := HSplitContainer.new()
var visuals := Visuals.new()
var switch_view: Button

func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 7)
	add_child(commands)
	create_button = Fields.button(commands, "+ New skill", _new_dialog.bind(false))
	Fields.button(commands, "Duplicate", _new_dialog.bind(true))
	switch_view = Fields.button(commands,"Visuals",_toggle_visuals)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", roundi(17 * scale_factor))
	commands.add_child(title)
	Fields.button(commands, "Undo", _history.bind(false))
	Fields.button(commands, "Redo", _history.bind(true))
	Fields.button(commands, "Discard", _discard)
	Fields.button(commands,"Register statuses…",_register_dialog).tooltip_text = "Review unregistered statuses used by this document. Save linked edits and add only the selected statuses to the catalog."
	var save := Fields.button(commands, "Review & save", _save_dialog)
	save.modulate = ACCENT
	add_child(split)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _column(split, "LIBRARY", 216)
	library_mode = Fields.picker(left,["Skills","Statuses"],0,["Browse skills and their AI rules.","Browse standalone statuses, including passive grants."],_library_mode)
	search.tooltip_text = "Filter the library by name, gameplay tag or related status."
	search.placeholder_text = "Find skill, tag, status…"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	left.add_child(search)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.item_selected.connect(func(i): open_skill(list.get_item_metadata(i)))
	left.add_child(list)
	var work := HSplitContainer.new()
	split.add_child(work)
	work.size_flags_horizontal = SIZE_EXPAND_FILL
	var center := _column(work, "EXECUTION", 238)
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	outline.hide_root = true
	outline.size_flags_vertical = SIZE_EXPAND_FILL
	outline.item_selected.connect(_selected)
	center.add_child(outline)
	center.add_child(actions)
	var right := _column(work, "DETAILS", 352)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.35
	details.size_flags_vertical = SIZE_EXPAND_FILL
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(details)
	visuals.scale_factor = scale_factor
	visuals.hide()
	visuals.refresh.connect(_schedule)
	visuals.selected.connect(func(doc): current_doc = doc)
	visuals.notice.connect(_message)
	visuals.confirm.connect(_confirm)
	add_child(visuals)
	summary.custom_minimum_size.y = 86 * scale_factor
	summary.selection_enabled = true
	summary.meta_clicked.connect(_follow_issue)
	add_child(summary)
	feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	feedback.modulate = ACCENT
	add_child(feedback)
	_set_commands_enabled(false)
	# The editor can restore a hidden main screen by changing visibility
	# independently of the plugin's _make_visible callback.
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()

func _status_visual(property: StringName) -> void:
	visuals.session = session
	visuals.target = current_doc
	visuals.field = property
	visuals.focus = -1
	visuals.index = -1
	visuals.response = -1
	visuals.preview.variant = 0
	visuals.preview.tick = 0
	_toggle_visuals()

func _toggle_visuals() -> void:
	visuals.visible = not visuals.visible
	split.visible = not visuals.visible
	switch_view.text = "Mechanics" if visuals.visible else "Visuals"
	summary.custom_minimum_size.y = (48 if visuals.visible else 86) * scale_factor
	_message(TIMELINE_HINT if visuals.visible else "Select a branch to add effects.")
	_render()

func _on_visibility_changed() -> void:
	if is_visible_in_tree(): ensure_library()

func _set_commands_enabled(enabled: bool) -> void:
	for child in commands.get_children():
		if child is Button: child.disabled = not enabled
	search.editable = enabled
	library_mode.disabled = not enabled

func ensure_library() -> void:
	if session: return
	if not catalog or library.is_empty(): _index()
	if library.is_empty():
		_message("No skills loaded. Check content/catalog.tres and reopen Skills to retry.")
		return
	_load(library[0].path)

func _column(parent: Control, caption: String, width: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width * scale_factor
	parent.add_child(column)
	var label := Label.new()
	label.text = caption
	label.modulate = ACCENT
	column.add_child(label)
	return column

func _index() -> void:
	catalog = ResourceLoader.load(Session.CATALOG, "", ResourceLoader.CACHE_MODE_IGNORE)
	library.clear()
	status_library.clear()
	references.clear()
	origins.clear()
	registered.clear()
	if not catalog: return
	for status in catalog.statuses:
		if status: registered[status.resource_path] = true
	for skill in catalog.skills:
		if skill: registered[skill.resource_path] = true
	assets = {"statuses":[], "visuals":[], "attributes":[], "weapons":catalog.weapons, "professions":catalog.professions}
	for job in catalog.professions:
		for attribute in job.attributes:
			if not assets.attributes.has(attribute): assets.attributes.append(attribute)
	var indexed := {}
	for folder in ["statuses","visuals","skills","ai","passives"]:
		var base: String = "res://content/" + folder + "/"
		for file in DirAccess.get_files_at(base):
			if not file.ends_with(".tres"): continue
			var value := ResourceLoader.load(base + file, "", ResourceLoader.CACHE_MODE_IGNORE)
			if not value: continue
			if folder != "visuals": _index_references(value)
			if value is SkillDefinition:
				_index_skill(value)
				indexed[value.resource_path] = true
			elif value is StatusDefinition:
				assets.statuses.append(value)
				indexed[value.resource_path] = true
			elif value is SkillVisual: assets.visuals.append(value)
	for skill in catalog.skills:
		if skill and not indexed.has(skill.resource_path):
			_index_skill(skill)
			_index_references(skill)
	for status in catalog.statuses:
		if status and not indexed.has(status.resource_path):
			assets.statuses.append(status)
			_index_references(status)
	for status: StatusDefinition in assets.statuses:
		var terms := [status.title,status.id,Session.Category.find_key(status.category),status.resource_path]
		terms.append_array(references.get(status.resource_path,[]))
		status_library.append({"title":status.title,"id":status.id,"path":status.resource_path,"terms":" ".join(terms).to_lower()})
	status_library.sort_custom(func(a,b): return a.title.naturalnocasecmp_to(b.title) < 0)
	library.sort_custom(func(a,b): return a.title.naturalnocasecmp_to(b.title) < 0)
	_filter(search.text)

func _index_references(source: Resource) -> void:
	var inactive := {}
	var links := Session.Links.scan(source,inactive)
	for path in links:
		var ref: Resource = links[path]
		if not ref is StatusDefinition: continue
		var file := ref.resource_path
		if not references.has(file): references[file] = []
		if not origins.has(file): origins[file] = []
		origins[file].append([source.resource_path,path])
		references[file].append(("Inactive" if inactive.has(path) else "Active") + "   " + source.resource_path.trim_prefix("res://content/") + "  " + path)

func _library_mode(index: int) -> void:
	library_mode.select(index)
	Fields.Options.update(library_mode)
	create_button.text = "+ New status" if index else "+ New skill"
	search.placeholder_text = "Find status, category, user…" if index else "Find skill, tag, status…"
	search.clear()
	_filter("")

func _index_skill(skill: SkillDefinition) -> void:
	var terms := [skill.title, skill.id, Types.labels(skill.type_flags)]
	for link in [skill.weapon, skill.profession]:
		if link: terms.append(link.title)
	if not Session.Store.Diagnostics.inspect_root(skill):
		terms.append_array(skill.gameplay_tags())
		for effect in skill.all_effects(true):
			terms.append(_name_of(effect))
			for status in effect.dependencies():
				if status: terms.append(status.title)
	library.append({"title":skill.title, "id":skill.id, "path":skill.resource_path, "terms":" ".join(terms).to_lower()})

func _filter(query: String) -> void:
	list.clear()
	for item in (status_library if library_mode.selected == 1 else library):
		if query.strip_edges() and not query.strip_edges().to_lower() in item.terms: continue
		var i := list.add_item(item.title + ("" if registered.has(item.path) else "  • draft"))
		list.set_item_metadata(i, item.path)
		list.set_item_tooltip(i, item.path)
		if session and session.primary().path == item.path: list.select(i)
	if list.is_anything_selected(): list.ensure_current_is_visible()

func open_skill(path: String) -> void:
	if not catalog: ensure_library()
	if not catalog: return
	if session and session.primary().path == path: return
	if session and session.dirty():
		_filter(search.text)
		_confirm("Leave current draft?", "Discard unsaved edits and open " + path.get_file() + "?", _load.bind(path), "Discard & open")
	else: _load(path)

func _load(path: String) -> void:
	var next := Session.new()
	next.open_file(path, catalog)
	if not next.primary():
		_message("Could not open " + path)
		return
	session = next
	_activate()

func _activate() -> void:
	_set_commands_enabled(true)
	chosen = session.root_selection()
	open_fields.clear()
	current_doc = session.primary()
	var mode := 1 if session.primary_status else 0
	if mode != library_mode.selected: _library_mode(mode)
	_filter(search.text)
	_message(TIMELINE_HINT if visuals.visible else "Select a branch to add effects. Changes stay in drafts until you save.")
	_render()

func _message(text: String) -> void:
	feedback.text = text
	feedback.tooltip_text = text

func _schedule() -> void:
	if pending: return
	pending = true
	_render.call_deferred()

func _render() -> void:
	pending = false
	rebuilding = true
	records.clear()
	outline.clear()
	var root := outline.create_item()
	var skill := session.primary().draft
	title.text = ("*  " if session.dirty() else "") + skill.title + ("    /    Unregistered" if not registered.has(session.primary().path) else "")
	title.tooltip_text = session.primary().path
	if visuals.visible:
		visuals.render(session,_scripts("view/vfx",VisualComponent))
		rebuilding = false
		_preview()
		return
	if session.skill: _branch(root, "Skill", session.skill, skill, "Skill  /  " + (Types.labels(skill.type_flags) if skill.type_flags else "Untyped"))
	for doc in session.documents():
		if doc.draft is StatusDefinition:
			_branch(root, Session.status_key(doc), doc, doc.draft, "Status  /  " + doc.draft.title)
			records[Session.status_key(doc)].item.set_tooltip_text(0,doc.path)
	if session.rule: _branch(root, "AI", session.rule, session.rule.draft, "AI  /  Automatic use")
	elif session.skill: _item(root, "AI", "AI  /  No rule", {"doc":session.skill})
	while not records.has(chosen) and "." in chosen: chosen = chosen.get_slice(".",0)
	if not records.has(chosen): chosen = session.root_selection()
	records[chosen].item.select(0)
	rebuilding = false
	_inspect(true)
	_preview()

func _item(parent: TreeItem, path: String, label: String, data: Dictionary) -> TreeItem:
	var item := outline.create_item(parent)
	item.set_text(0, label)
	item.set_tooltip_text(0, path)
	item.set_metadata(0, path)
	data.item = item
	records[path] = data
	return item

func _branch(parent: TreeItem, path: String, doc: Doc, node: Resource, label: String, link := {}) -> void:
	var data := {"doc":doc, "node":node}
	data.merge(link)
	var item := _item(parent, path, label, data)
	if node == doc.draft: item.set_custom_color(0, ACCENT)
	if node != doc.draft and Graph.external(node): return
	if node is StatusDefinition:
		for section in Fields.StatusForms.sections(node):
			var page := _item(item,path+"."+section,Fields.StatusForms.caption(node,section),{"doc":doc,"node":node,"section":section})
			page.set_tooltip_text(0,Fields.StatusForms.guidance(node,section))
	for slot: Slots in Slots.for_owner(node):
		var sub := path + "." + slot.field
		var group := _item(item, sub, slot.label, {"doc":doc,"owner":node,"slot":slot})
		group.set_custom_color(0, Color("a0b4d2"))
		group.set_tooltip_text(0, Fields.Help.describe(node,slot.field) + "\n" + sub)
		var value: Variant = node.get(slot.field)
		var children: Array = value if slot.many else [value]
		for i in children.size():
			var child: Resource = children[i]
			var suffix := "[%d]" % i if slot.many else ".value"
			if not child:
				if slot.many:
					var missing := _item(group,sub+suffix,"%d   Missing entry" % (i+1),{"doc":doc,"owner":node,"slot":slot,"index":i,"missing":true})
					missing.set_custom_color(0,Color("ffbf83"))
				continue
			var text := ("%d   " % (i+1) if slot.many else "") + _name_of(child)
			if child is TriggeredReaction: text = "%d   %s   •   %s" % [i+1,str(CombatReaction.Hook.find_key(child.trigger)).capitalize(),child.key]
			if child is ApplyStatusEffect and child.status: text += "  •  " + child.status.title
			_branch(group, sub + suffix, doc, child, text, {"owner":node, "slot":slot, "index":i if slot.many else -1})

func _name_of(node: Resource) -> String:
	return node.get_script().resource_path.get_file().get_basename().trim_suffix("_effect").capitalize()

func _selected() -> void:
	if rebuilding or not outline.get_selected(): return
	chosen = outline.get_selected().get_metadata(0)
	_inspect(false)

func _inspect(keep_scroll: bool) -> void:
	var y := details.scroll_vertical if keep_scroll else 0
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	if form:
		details.remove_child(form)
		form.queue_free()
	form = Fields.new()
	form.expanded = open_fields
	form.requested = requested
	requested = ""
	form.scale_factor = scale_factor
	form.size_flags_horizontal = SIZE_EXPAND_FILL
	form.refresh.connect(_schedule)
	form.preview_ranks = preview_ranks
	form.notice.connect(_message)
	form.fork_status.connect(_fork)
	form.edit_status.connect(_edit_status)
	form.review_types.connect(_conversion)
	details.add_child(form)
	var entry: Dictionary = records[chosen]
	current_doc = entry.doc
	current_doc.selection = chosen
	form.heading(entry.item.get_text(0))
	if entry.has("node"):
		if entry.has("owner"):
			Fields.button(actions, "Remove", _remove.bind(entry))
			Fields.button(actions, "Make unique", _unique.bind(entry))
			if entry.index >= 0:
				Fields.button(actions, "↑", _move.bind(entry,-1)).disabled = entry.index == 0
				Fields.button(actions, "↓", _move.bind(entry,1)).disabled = entry.index+1 == entry.owner.get(entry.slot.field).size()
				Fields.button(actions, "Copy", _copy.bind(entry))
		if entry.node != current_doc.draft and Graph.external(entry.node):
			form.note("Shared file   " + entry.node.resource_path + ". Make unique to edit locally.")
		else:
			var choices := assets.duplicate()
			choices.statuses = session.status_choices(assets.statuses)
			form.show_node(current_doc, entry.node, choices,entry.get("section",""))
			if entry.get("section","") == "Presentation":
				Fields.button(form,"Edit status visual",_status_visual.bind(&"visual")).tooltip_text = "Open this status profile in Visuals. Mechanics returns to this section."
				if entry.node is EmpowermentDefinition:
					Fields.button(form,"Edit empowered visual",_status_visual.bind(&"empowered_visual")).tooltip_text = "Open the profile for actions using this empowerment."
			if entry.node is StatusDefinition and not entry.has("section"):
				var users: Array = references.get(current_doc.path,[])
				form.heading("Saved references  /  %d" % users.size())
				for i in users.size():
					var where: Array = origins[current_doc.path][i]
					var link := Fields.button(form,users[i],_reference.bind(where[0],where[1]))
					link.alignment = HORIZONTAL_ALIGNMENT_LEFT
					link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
					link.tooltip_text = "Open saved reference at " + users[i]
				Fields.button(form,"Rename status ID…",_rename_status.bind(current_doc)).tooltip_text = "Check dependencies and change this status ID without moving its file."
			for slot: Slots in Slots.for_owner(entry.node):
				Fields.button(actions, "+ " + slot.label, _select_path.bind(chosen + "." + slot.field))
	elif entry.has("slot"):
		if entry.has("missing"):
			Fields.button(actions,"Remove",_remove.bind(entry))
			form.note("Choose a replacement for this position or remove the missing entry.")
		_palette(entry)
	else:
		Fields.button(form, "+ Create AI rule", func(): session.add_rule(); _schedule())
	details.set_deferred("scroll_vertical", y)

func _select_path(path: String) -> void:
	records[path].item.select(0)
	outline.scroll_to_item(records[path].item)

func _palette(entry: Dictionary) -> void:
	var slot: Slots = entry.slot
	if not slot.many and entry.owner.get(slot.field): form.note("Choosing a new item replaces the current one. Undo restores it.")
	if slot.field == &"effects" or slot.field == &"strike":
		Fields.button(form, "+ Weapon hit with branches", _insert.bind(entry, Session.weapon_hit))
	if slot.field == &"on_damage_self": Fields.button(form, "+ Recover 25% of hit damage", _insert.bind(entry, _leech))
	if slot.field == &"reactions":
		Fields.button(form, "+ Every third attack → Blind", _insert.bind(entry, _third_hit))
	if entry.owner is SkillDefinition:
		for kind in Types.selected(entry.owner.type_flags):
			if kind in [&"stance", &"curse", &"buff", &"sigil", &"enhancement", &"imbuement", &"enchantment", &"flash_enchantment"]:
				Fields.button(form, "+ New " + String(kind).capitalize() + " status", _starter_status.bind(kind,entry.get("index",-1)))
	var scripts := []
	match slot.field:
		&"reactions": scripts.append(TriggeredReaction)
		&"rankings": scripts.append(TargetRanking)
		&"conditions": scripts = _scripts("ai", AICondition)
		_: scripts = _scripts("effects", SkillEffect)
	for script: Script in scripts:
		var sample: Resource = script.new()
		if slot.accepts(entry.owner, sample):
			Fields.button(form, "+ " + _name_of(sample), _insert.bind(entry, script.new))

func _scripts(folder: String, base: Script) -> Array:
	if available.has(folder): return available[folder]
	var scripts := []
	var dir := "res://combat/" + folder + "/"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"): continue
		var script: Script = load(dir + file)
		if script == base or not script.is_tool() or script.is_abstract(): continue
		var ancestor := script.get_base_script()
		while ancestor:
			if ancestor == base:
				scripts.append(script)
				break
			ancestor = ancestor.get_base_script()
	available[folder] = scripts
	return scripts

func _starter_status(kind: StringName, missing := -1) -> void:
	var draft: SkillDefinition = session.skill.draft
	var preset := Session.new()
	var id := _next_status_id()
	preset.folder = session.folder
	preset.create(id, draft.title, Types.bit(kind))
	var application: ApplyStatusEffect = preset.skill.draft.effects[0]
	var inserted := session.skill.fill_missing(draft,&"effects",missing,application) if missing >= 0 else session.skill.insert(draft,&"effects",application)
	if inserted:
		session.statuses.append(preset.statuses[0])
		chosen = Session.status_key(preset.statuses[0])
		_schedule()

func _leech() -> HealEffect:
	var heal := HealEffect.new()
	heal.basis = HealEffect.HealBasis.HIT_DAMAGE_PERCENT
	heal.amount = 25
	return heal

func _third_hit() -> TriggeredReaction:
	var rule := TriggeredReaction.new()
	rule.trigger = CombatReaction.Hook.AFTER_HIT
	rule.required_tags.append(&"attack")
	rule.every = 3
	rule.recipient = TriggeredReaction.Role.TARGET
	var blind := ApplyStatusEffect.new()
	blind.status = load("res://content/statuses/blind.tres")
	blind.duration_override = 4
	blind.override_types = true
	rule.effects.append(blind)
	return rule

func _insert(entry: Dictionary, factory: Callable) -> void:
	var child: Resource = factory.call()
	if child is TriggeredReaction:
		var number := 1
		while entry.owner.reactions.any(func(r): return r and r.key == StringName("trigger_%d" % number)): number += 1
		child.key = StringName("trigger_%d" % number)
	if entry.has("missing"):
		if current_doc.fill_missing(entry.owner,entry.slot.field,entry.index,child): _schedule()
	elif current_doc.insert(entry.owner, entry.slot.field, child):
		chosen += "[%d]" % (entry.owner.get(entry.slot.field).size()-1) if entry.slot.many else ".value"
		_schedule()

func _remove(entry: Dictionary) -> void:
	var items: Variant = null
	if entry.index >= 0:
		items = entry.owner.get(entry.slot.field).duplicate()
		items.remove_at(entry.index)
	if current_doc.edit(entry.owner, entry.slot.field, items):
		chosen = entry.item.get_parent().get_metadata(0)
		_schedule()

func _unique(entry: Dictionary) -> void:
	if current_doc.make_unique(entry.owner, entry.slot.field, entry.index): _schedule()

func _move(entry: Dictionary, delta: int) -> void:
	var items: Array = entry.owner.get(entry.slot.field).duplicate()
	items.remove_at(entry.index)
	items.insert(entry.index + delta, entry.node)
	var path: String = entry.item.get_parent().get_metadata(0) + "[%d]" % (entry.index+delta)
	if current_doc.apply_changes("Move", [[entry.owner,entry.slot.field,items]], path):
		chosen = path
		_schedule()

func _copy(entry: Dictionary) -> void:
	var copy := current_doc.copy_branch(entry.node)
	if current_doc.insert(entry.owner, entry.slot.field, copy, entry.index+1): _schedule()

func _history(forward: bool) -> void:
	if not current_doc: return
	if current_doc.redo() if forward else current_doc.undo():
		if not visuals.visible: chosen = current_doc.selection
		_schedule()
	else: _message("No more changes in " + current_doc.path.get_file())

func _show_problems(doc: Doc, problems: Array, detached := false) -> void:
	for problem in problems:
		if not review_links: summary.add_text("\nReview before saving" if summary.get_parsed_text() else "Review before saving")
		summary.push_color(Color("ffbf83"))
		summary.add_text("\n" + doc.path.get_file() + "   " + problem.message)
		summary.pop()
		if detached: summary.add_text("  Detached. Undo the unlink or relink to edit.")
		for path in problem.paths:
			var route := Route.new()
			route.resolve(session,doc,path,visuals.target)
			var link := {"doc":doc,"revision":doc.revision,"path":path,"session":session}
			review_links.append(link)
			summary.add_text("\n    ")
			summary.push_meta(link)
			summary.push_color(ACCENT)
			summary.add_text(" → ".join(route.labels))
			summary.pop()
			summary.pop()
			summary.add_text("   " + doc.path + "  " + path)
			if route.file != doc.path: summary.add_text("   → " + route.file)
			if route.fallback: summary.add_text("  " + route.fallback.strip_edges())

func _follow_issue(link: Dictionary) -> void:
	var doc: Doc = link.doc
	if pending or link.session != session or doc.revision != link.revision or doc not in session.documents():
		_render()
		_message("Review refreshed. Choose a current link, or relink detached edits first.")
		return
	var route := Route.new()
	route.resolve(session,doc,link.path,visuals.target)
	visuals.visible = not route.field.is_empty()
	split.visible = not visuals.visible
	switch_view.text = "Mechanics" if visuals.visible else "Visuals"
	if visuals.visible:
		visuals.session = session
		visuals.target = route.target
		visuals.field = route.field
		visuals.focus = route.focus
		visuals.index = route.index
		visuals.response = route.response
		visuals.requested = route.requested
		visuals.preview.variant = 0
	else:
		chosen = route.outline
		requested = route.requested
	_render()
	var panel := visuals.form if visuals.visible else form
	var scroll := visuals.scroll if visuals.visible else details
	if not visuals.visible: outline.scroll_to_item(records[chosen].item)
	var hint := route.fallback
	if not panel.highlighted and panel.get_child_count():
		panel.mark(panel.get_child(0))
		if route.requested and not hint: hint = "Field unavailable here. Inspect the file at the listed path."
	_message((hint + "  " if hint else "") + route.file + "  " + link.path)
	if panel.highlighted and is_inside_tree():
		await get_tree().process_frame
		if is_instance_valid(panel) and panel.is_inside_tree() and panel.highlighted:
			scroll.ensure_control_visible(panel.highlighted)

func _preview() -> void:
	summary.clear()
	review_links.clear()
	summary.show()
	var docs := session.documents()
	var view := Session.Store.DraftGraph.new(docs)
	var issues := view.inspect(docs)
	for doc in docs: _show_problems(doc,issues.get(doc,[]))
	var blocked := not review_links.is_empty()
	var detached := session.detached_edits()
	if detached:
		var all_issues := Session.Store.inspect(session.documents(true))
		for doc in detached: _show_problems(doc,all_issues.get(doc,[]),true)
	summary.custom_minimum_size.y = (118 if review_links else 48 if visuals.visible else 86) * scale_factor
	if visuals.visible:
		visuals.preview.lab.disabled = blocked or (visuals.style != null and not visuals.preview.frame.style)
		if not review_links: summary.hide()
		return
	if review_links: return
	var draft := view.project(session.skill.draft) as SkillDefinition if session.skill else null
	if draft:
		var lines := PackedStringArray()
		for effect in draft.effects: lines.append(effect.describe())
		summary.add_text("Effects    " + "   ·   ".join(lines) + "\n")
		summary.add_text("Action tags    " + ", ".join(draft.gameplay_tags()) + "\n")
	else:
		summary.add_text(session.primary_status.draft.description + "\n")
	for status_doc in docs:
		if not status_doc.draft is StatusDefinition: continue
		var status := view.project(status_doc.draft) as StatusDefinition
		var detail := status.modifier_summary()
		if status is EmpowermentDefinition:
			for bonus in status.bonuses: detail += " " + bonus.describe()
		summary.add_text(status.title + "    " + detail + "\n")
		if status.stacking_text(): summary.add_text(status.stacking_text() + "\n")
		for behavior in status.behaviors:
			var label := Fields.StatusForms.entry_name(behavior)
			if behavior is PeriodicDamageBehavior: label += " every %ss" % behavior.interval
			if behavior is MitigationBehavior: label += " on first hit" if behavior.consume else " on each hit"
			summary.add_text(label+"\n")
		for reaction in status.reactions:
			var payload := PackedStringArray()
			for part in reaction.effects: payload.append(part.describe())
			summary.add_text("%s   •   every %d (%s)   →   %s\n" % [CombatReaction.Hook.keys()[reaction.trigger].capitalize(), reaction.every, TriggeredReaction.Scope.keys()[reaction.scope].capitalize(), ", ".join(payload)])
	if session.rule:
		var rule := view.project(session.rule.draft) as SkillRule
		summary.add_text("AI    " + ("Manual only" if rule.manual_only else rule.describe() if rule.describe() else "Use when eligible"))
	if draft and draft.scaling_description(): summary.add_text("\nScaling    " + draft.scaling_description())

func _reference(file: String, path: String) -> void:
	for doc in session.documents():
		if doc.path == file:
			_focus_reference(doc,path)
			return
	var source := ResourceLoader.load(file,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not source: return
	if not (source is SkillDefinition or source is SkillRule or source is StatusDefinition):
		# Passives have no workbench document. Inspect the exact nested owner.
		var owner: Resource = source
		for part in path.trim_prefix("$.").split("."):
			var child: Variant = owner.get(part.get_slice("[",0))
			if "[" in part:
				var index := part.get_slice("[",1).to_int()
				if not child is Array or index >= child.size():
					_message("Saved reference moved. Refresh the library.")
					return
				child = child[index]
			if child is StatusDefinition: break
			if child is Resource: owner = child
		if Engine.is_editor_hint(): EditorInterface.edit_resource(owner)
		_message(file + "  " + path + "  ·  Opened in Inspector")
		return
	if session.dirty():
		_confirm("Leave current draft?","Discard unsaved edits and open " + file + "?",_open_reference.bind(source,path),"Discard & open")
	else: _open_reference(source,path)

func _open_reference(source: Resource, path: String) -> void:
	var next := Session.new()
	if source is SkillRule:
		if not source.skill or not Graph.external(source.skill):
			_message("The rule has no external skill.")
			return
		next.open_file(source.skill.resource_path,catalog)
		next.rule = Doc.new(source)
	else: next.open_file(source.resource_path,catalog)
	if not next.primary(): return
	session = next
	_activate()
	_focus_reference(next.rule if source is SkillRule else next.primary(),path)

func _focus_reference(doc: Doc, path: String) -> void:
	if pending: _render()
	_follow_issue({"session":session,"doc":doc,"revision":doc.revision,"path":path})

func _review_text(dialog: Node, text: String) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.custom_minimum_size = (Vector2(660,300)*scale_factor).min(get_viewport_rect().size*Vector2(.82,.48))
	label.selection_enabled = true
	label.text = text
	dialog.add_child(label)
	return label

func _rename_status(doc: Doc) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Rename status ID"
	dialog.ok_button_text = "Rename in draft"
	dialog.dialog_hide_on_ok = false
	var box := VBoxContainer.new()
	dialog.add_child(box)
	var id := LineEdit.new()
	id.text = String(doc.draft.id)
	id.tooltip_text = "Change the gameplay ID. Existing file paths and resource references stay intact."
	box.add_child(id)
	var report := _review_text(box,"")
	var info := "File stays at " + doc.path + "\nCheck any scripts or external data using the old ID as text.\nSaved references\n" + "\n".join(references.get(doc.path,[]))
	report.text = info
	dialog.confirmed.connect(func():
		var problem := Impact.rename_problem(doc,id.text,session.status_choices(assets.statuses),catalog,session.documents(true))
		if problem:
			report.text = problem + "\n\n" + info
			report.scroll_to_line(0)
			return
		doc.edit(doc.draft,&"id",StringName(id.text))
		dialog.queue_free()
		_render()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _confirm(caption: String, text: String, callback: Callable, action := "Apply") -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = caption
	if text.length() > 450 or text.count("\n") > 8: _review_text(dialog,text)
	else: dialog.dialog_text = text
	dialog.ok_button_text = action
	add_child(dialog)
	dialog.confirmed.connect(callback)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _conversion(mask: int) -> void:
	var plan := session.conversion(mask)
	if plan.conflict:
		_message(plan.text.replace("\n","   "))
		return
	_confirm("Review skill types", plan.text, func():
		if session.skill.apply_changes("Change types", plan.changes): _schedule()
		else: _message("Type change refused. Check for shared parameters.")
	)

func _edit_status(source: StatusDefinition) -> void:
	for active in session.statuses:
		if active.path == source.resource_path:
			chosen = Session.status_key(active)
			_schedule()
			return
	var users: Array = references.get(source.resource_path,[])
	_confirm("Edit linked status?", source.resource_path + "\nChanges affect all users of this file.\nSaved references   " + "\n".join(users), func():
		var linked: Doc = Doc.open(source.resource_path)
		if not linked: return
		session.statuses.append(linked)
		chosen = Session.status_key(linked)
		_schedule()
	, "Open linked file")

func _next_status_id() -> String:
	var base := String(session.primary().draft.id) + "_status"
	var id := base
	var n := 1
	while FileAccess.file_exists(session.folder + "statuses/" + id + ".tres") or session.statuses.any(func(d): return d.draft.id == StringName(id)) or status_library.any(func(item): return item.id == StringName(id)):
		n += 1
		id = base + str(n)
	return id

func _fork(application: Resource, field: StringName) -> void:
	var source: StatusDefinition = application.get(field)
	if not source: source = Session.starter_empowerment() if application is GrantEmpowermentEffect else StatusDefinition.new()
	var id := _next_status_id()
	var doc := current_doc
	_confirm("Create independent status", "Create " + id + ".tres and change only this reference? Other references keep their original status.", func():
		var created := session.status_draft(source, id)
		if doc.edit(application, field, created.draft):
			chosen = Session.status_key(created)
			_schedule()
		else:
			session.statuses.erase(created)
			_message("Could not attach the new status to this field.")
	)

func _discard() -> void:
	if not session: return
	var path := session.primary().path
	if not FileAccess.file_exists(path):
		path = status_library[0].path if session.primary_status and status_library else library[0].path
	_confirm("Discard drafts", "Reload from disk and discard this session's changes?", _load.bind(path), "Discard")

func _new_dialog(copy: bool) -> void:
	if copy and not session: return
	if session and session.dirty():
		_message("Save or discard the current drafts before creating another document.")
		return
	var dialog := ConfirmationDialog.new()
	var status_mode := session.primary_status != null if copy else library_mode.selected == 1
	dialog.title = ("Duplicate " if copy else "New ") + ("status" if status_mode else "skill")
	dialog.ok_button_text = "Create draft"
	# Wrapped hints can report a very tall minimum before the first layout.
	# Bound the form to the viewport and keep the dialog footer outside it.
	var viewport_size := get_viewport_rect().size
	var content := ScrollContainer.new()
	content.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.follow_focus = true
	content.custom_minimum_size = Vector2(420,220) * scale_factor
	content.custom_minimum_size = content.custom_minimum_size.min(viewport_size * Vector2(.85,.55))
	dialog.add_child(content)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_child(body)
	var name_field := LineEdit.new()
	name_field.tooltip_text = "Name shown in the skill library and in combat. Editing it also suggests a file ID."
	name_field.placeholder_text = "Status title" if status_mode else "Skill title"
	if status_mode: name_field.tooltip_text = "Name shown for this status in the library and in combat."
	if copy: name_field.text = session.primary().draft.title + " Copy"
	body.add_child(name_field)
	var id := LineEdit.new()
	id.tooltip_text = "Unique lowercase identifier used for the skill and AI filenames. Use underscores between words."
	if status_mode: id.tooltip_text = "Unique lowercase ID for the status and its file. Use underscores between words."
	id.placeholder_text = "File ID, e.g. leeching_venom"
	id.text = name_field.text.to_snake_case()
	body.add_child(id)
	name_field.text_changed.connect(func(text): id.text = text.to_snake_case().replace(" ","_"))
	var types := ["Untyped"]
	for kind in Types.IDS: types.append(String(kind).capitalize())
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var hints := [Session.hint(&"")]
	for kind in Types.IDS: hints.append(Session.hint(kind))
	if status_mode:
		types = ["Status","Empowerment"]
		hints = ["Create a general status. Choose its category and stacking in Details.","Start with one use and 20% increased spell damage. Adjust filters and bonuses in Details."]
	var picker := Fields.picker(body, types, 0, hints, func(i): hint.text = hints[i])
	picker.visible = not copy
	hint.text = "Copy the active document. External assets stay linked." if copy else hints[0]
	body.add_child(hint)
	var error := Label.new()
	error.modulate = Color("ffbf83")
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(error)
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(func():
		var mask := 1 << (picker.selected-1) if picker.selected else 0
		var reason := start_status(id.text,name_field.text.strip_edges(),picker.selected == 1,copy) if status_mode else start_draft(id.text, name_field.text.strip_edges(), mask, copy)
		if reason:
			error.text = reason
			content.ensure_control_visible.call_deferred(error)
		else: dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	name_field.grab_focus()

func start_status(id: String, caption: String, empowerment := false, copy := false) -> String:
	if not caption or not Session.valid_id(id): return "Enter a title and a lowercase identifier."
	for item in status_library:
		if item.id == StringName(id): return "This status ID is already taken."
	var fresh := Session.new()
	var source: StatusDefinition = Session.starter_empowerment() if empowerment else StatusDefinition.new()
	if copy: source = session.primary_status.draft
	fresh.create_status(id,caption,source)
	if FileAccess.file_exists(fresh.primary().path): return "This status file already exists."
	session = fresh
	_activate()
	return ""

func start_draft(id: String, caption: String, mask: int, copy: bool) -> String:
	if not caption or not Session.valid_id(id): return "Enter a title and a lowercase identifier."
	for item in library:
		if item.id == StringName(id): return "This skill ID is already taken."
	var fresh := Session.new()
	fresh.create(id, caption, mask, session if copy else null)
	for doc in fresh.documents():
		if FileAccess.file_exists(doc.path): return "File already exists in " + doc.path.get_base_dir()
		if doc.draft is StatusDefinition:
			for status in assets.statuses:
				if status.id == doc.draft.id: return "This status ID is already taken."
	session = fresh
	_activate()
	return ""

func _register_dialog() -> void:
	if not session: return
	if Session.Store.inspect(session.documents()):
		_preview()
		_message("Resolve the linked document errors before registering statuses.")
		return
	var review := session.review_registration()
	if review.errors:
		_message("\n".join(review.errors))
		return
	if not review.candidates:
		_message("All linked statuses are already registered or this document has no statuses.")
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Review status registration"
	dialog.ok_button_text = "Save & register"
	dialog.get_ok_button().disabled = true
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = (Vector2(680,420)*scale_factor).min(get_viewport_rect().size*Vector2(.85,.65))
	dialog.add_child(scroll)
	var body := Fields.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(body)
	body.heading("Append selected statuses to " + Session.CATALOG)
	body.note("Select the statuses to register and their active dependencies. Inactive references keep their settings without requiring registration. Skill availability and progression stay unchanged.")
	var warning := Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.modulate = Color("ffbf83")
	body.add_child(warning)
	for path: String in review.candidates:
		var doc: Doc = review.candidates[path]
		var status: StatusDefinition = doc.draft
		var check := CheckBox.new()
		check.text = "%s   •   %s   •   %s" % [status.title,status.id,str(Session.Category.find_key(status.category)).capitalize()]
		check.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		check.tooltip_text = "Add this definition to the status catalog.\n" + path
		if references.has(path): check.tooltip_text += "\nSaved references\n" + "\n".join(references[path])
		body.add_child(check)
		body.note(path + ("   (new)" if not FileAccess.file_exists(path) else ""))
		for usage in review.users.get(path,[]): body.note(usage)
		check.toggled.connect(func(on):
			if on: review.selected.append(path)
			else: review.selected.remove_at(review.selected.find(path))
			var issues := review.selection_errors()
			dialog.get_ok_button().disabled = not issues.is_empty()
			warning.text = "\n".join(issues)
		)
	var impact := Impact.report(catalog,session.documents())
	if impact: body.note(impact)
	body.heading("Files to write")
	body.note("\n".join(review.writes) + ("\n" if review.writes else "") + Session.CATALOG)
	if review.writes: body.note("All linked edits will be saved, including unchecked drafts. Only checked statuses will be registered.")
	if session.detached_edits(): body.note("Detached edits will remain unsaved.")
	dialog.confirmed.connect(_save.bind(review.writes.duplicate(),false,review))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _save_dialog() -> void:
	if not session or not session.dirty():
		_message("No unsaved changes.")
		return
	var paths := PackedStringArray()
	var docs := session.documents()
	if Session.Store.inspect(docs):
		_preview()
		_message("Resolve the listed problems before saving.")
		return
	for doc in docs:
		if doc.dirty(): paths.append(doc.path)
	var detached := session.detached_edits()
	var impact := Impact.report(catalog,docs)
	if not detached:
		_confirm("Review files", "\n".join(paths) + "\n\n" + impact + "\nCatalog registration and starting availability stay unchanged.", _save.bind(paths), "Save files")
		return
	var extra := PackedStringArray()
	var problems := PackedStringArray()
	var issues := Session.Store.inspect(session.documents(true))
	for doc in detached: extra.append(doc.path)
	for doc in issues:
		for issue in issues[doc]: problems.append(doc.path + "  " + ", ".join(issue.paths) + "  " + issue.message)
	var dialog := ConfirmationDialog.new()
	dialog.title = "Review detached edits"
	dialog.dialog_text = ("Linked changes\n" + "\n".join(paths) + "\n\n" if paths else "")
	dialog.dialog_text += "No longer linked to this document\n" + "\n".join(extra)
	dialog.dialog_text += "\n\nSaving these files affects other users. Cancel to undo or relink."
	if problems:
		dialog.dialog_text += "\n\nResolve before saving all\n" + "\n".join(problems)
		dialog.get_ok_button().disabled = true
	if not problems:
		var all := Impact.report(catalog,session.documents(true))
		if all != impact: impact += "\n\nIf saving all files\n" + all
	if impact:
		_review_text(dialog,dialog.dialog_text + "\n\n" + impact)
		dialog.dialog_text = ""
	dialog.ok_button_text = "Save all listed files"
	dialog.confirmed.connect(_save.bind(paths + extra,true))
	if paths:
		var linked := dialog.add_button("Save linked only")
		linked.tooltip_text = "Keep detached changes pending in this session."
		linked.pressed.connect(_save.bind(paths,false))
		linked.pressed.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func _save(paths: PackedStringArray, include_detached := false, registration: Registration = null) -> void:
	var errors := session.save(include_detached,registration)
	if errors:
		_message(errors[0])
		summary.clear()
		review_links.clear()
		summary.show()
		summary.custom_minimum_size.y = 118 * scale_factor
		summary.add_text(("Registration failed\n" if registration else "Save failed\n") + "\n".join(errors))
		if not registration and errors[0].begins_with("Catalog "):
			summary.add_text("\nIf you linked an unregistered status, use Register statuses… to review it with these edits.")
		else:
			summary.add_text("\nIf a file changed, compare it with your draft before reopening.")
		var issues := Session.Store.inspect(session.documents(include_detached))
		for doc in issues: _show_problems(doc,issues[doc],doc in session.detached_edits())
		summary.scroll_to_line(0)
		return
	if registration: paths.append(Session.CATALOG)
	saved.emit(paths)
	_index()
	_render()
	if session.dirty():
		_message("Linked files saved. Detached edits remain unsaved. Review & save again or Discard to drop them.")
	elif registration: _message("Registered " + ", ".join(registration.selected))
	else: _message("Saved " + ", ".join(paths))
