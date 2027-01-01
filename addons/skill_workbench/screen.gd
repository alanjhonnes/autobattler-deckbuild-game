@tool
extends VBoxContainer

const Session = preload("session.gd")
const Route = preload("issue_route.gd")
const Visuals = preload("visuals.gd")
const Fields = preload("fields.gd")
const Doc = Session.Document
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
	Fields.button(commands, "+ New skill", _new_dialog.bind(false))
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
	var save := Fields.button(commands, "Review & save", _save_dialog)
	save.modulate = ACCENT
	add_child(split)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _column(split, "LIBRARY", 216)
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
	registered.clear()
	if not catalog: return
	for skill in catalog.skills:
		if skill: registered[skill.resource_path] = true
	assets = {"statuses":[], "visuals":[], "attributes":[], "weapons":catalog.weapons, "professions":catalog.professions}
	for job in catalog.professions:
		for attribute in job.attributes:
			if not assets.attributes.has(attribute): assets.attributes.append(attribute)
	var indexed := {}
	for folder in ["statuses","visuals","skills"]:
		var base: String = "res://content/" + folder + "/"
		for file in DirAccess.get_files_at(base):
			if not file.ends_with(".tres"): continue
			var value := ResourceLoader.load(base + file, "", ResourceLoader.CACHE_MODE_IGNORE)
			if value is SkillDefinition:
				_index_skill(value)
				indexed[value.resource_path] = true
			elif value is StatusDefinition or value is SkillVisual: assets[folder].append(value)
	for skill in catalog.skills:
		if skill and not indexed.has(skill.resource_path): _index_skill(skill)
	library.sort_custom(func(a,b): return a.title.naturalnocasecmp_to(b.title) < 0)
	_filter(search.text)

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
	for item in library:
		if query.strip_edges() and not query.strip_edges().to_lower() in item.terms: continue
		var i := list.add_item(item.title + ("" if registered.has(item.path) else "  • draft"))
		list.set_item_metadata(i, item.path)
		list.set_item_tooltip(i, item.path)
		if session and session.skill.path == item.path: list.select(i)
	if list.is_anything_selected(): list.ensure_current_is_visible()

func open_skill(path: String) -> void:
	if not catalog: ensure_library()
	if not catalog: return
	if session and session.skill.path == path: return
	if session and session.dirty():
		_filter(search.text)
		_confirm("Leave skill?", "Discard unsaved edits and open " + path.get_file() + "?", _load.bind(path), "Discard & open")
	else: _load(path)

func _load(path: String) -> void:
	var next := Session.new()
	next.open_file(path, catalog)
	if not next.skill:
		_message("Could not open " + path)
		return
	session = next
	_activate()

func _activate() -> void:
	_set_commands_enabled(true)
	chosen = "Skill"
	open_fields.clear()
	current_doc = session.skill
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
	var skill: SkillDefinition = session.skill.draft
	title.text = ("*  " if session.dirty() else "") + skill.title + ("    /    Unregistered" if not registered.has(session.skill.path) else "")
	title.tooltip_text = session.skill.path
	if visuals.visible:
		visuals.render(session,_scripts("view/vfx",VisualComponent))
		rebuilding = false
		_preview()
		return
	_branch(root, "Skill", session.skill, skill, "Skill  /  " + (Types.labels(skill.type_flags) if skill.type_flags else "Untyped"))
	for doc in session.documents():
		if doc.draft is StatusDefinition: _branch(root, "Status " + String(doc.draft.id), doc, doc.draft, "Status  /  " + doc.draft.title)
	if session.rule: _branch(root, "AI", session.rule, session.rule.draft, "AI  /  Automatic use")
	else: _item(root, "AI", "AI  /  No rule", {"doc":session.skill})
	while not records.has(chosen) and "." in chosen: chosen = chosen.get_slice(".",0)
	if not records.has(chosen): chosen = "Skill"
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
			form.show_node(current_doc, entry.node, assets)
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
		chosen = "Status " + id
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
	for doc in session.documents(): _show_problems(doc,doc.problems())
	var blocked := not review_links.is_empty()
	for doc in session.detached_edits(): _show_problems(doc,doc.problems(),true)
	summary.custom_minimum_size.y = (118 if review_links else 48 if visuals.visible else 86) * scale_factor
	if visuals.visible:
		visuals.preview.lab.disabled = blocked or (visuals.style != null and not visuals.preview.frame.style)
		if not review_links: summary.hide()
		return
	if review_links: return
	var draft := session.preview_skill()
	var lines := PackedStringArray()
	for effect in draft.effects: lines.append(effect.describe())
	summary.add_text("Effects    " + "   ·   ".join(lines) + "\n")
	summary.add_text("Action tags    " + ", ".join(draft.gameplay_tags()) + "\n")
	for status_doc in session.statuses:
		if status_doc not in session.documents(): continue
		var status: StatusDefinition = status_doc.draft
		var detail := status.modifier_summary()
		if status is EmpowermentDefinition:
			for bonus in status.bonuses: detail += " " + bonus.describe()
		summary.add_text(status.title + "    " + detail + "\n")
		for reaction in status.reactions:
			var payload := PackedStringArray()
			for part in reaction.effects: payload.append(part.describe())
			summary.add_text("%s   •   every %d (%s)   →   %s\n" % [CombatReaction.Hook.keys()[reaction.trigger].capitalize(), reaction.every, TriggeredReaction.Scope.keys()[reaction.scope].capitalize(), ", ".join(payload)])
	if session.rule:
		var rule: SkillRule = session.rule.draft
		summary.add_text("AI    " + ("Manual only" if rule.manual_only else rule.describe() if rule.describe() else "Use when eligible"))
	if draft.scaling_description(): summary.add_text("\nScaling    " + draft.scaling_description())

func _confirm(caption: String, text: String, callback: Callable, action := "Apply") -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = caption
	dialog.dialog_text = text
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

func _edit_status(application: ApplyStatusEffect) -> void:
	var source := application.status
	for active in session.statuses:
		if active.path == source.resource_path:
			chosen = "Status " + String(source.id)
			_schedule()
			return
	var users := PackedStringArray()
	for skill in catalog.skills:
		for effect in skill.all_effects(true):
			if effect is ApplyStatusEffect and effect.status and effect.status.resource_path == source.resource_path:
				users.append(skill.title)
				break
	_confirm("Edit linked status?", source.resource_path + "\nChanges affect all users of this file.\nCatalog applications   " + ", ".join(users), func():
		var linked: Doc = Doc.open(source.resource_path)
		if not linked: return
		session.statuses.append(linked)
		chosen = "Status " + String(source.id)
		_schedule()
	, "Open linked file")

func _next_status_id() -> String:
	var base := String(session.skill.draft.id) + "_status"
	var id := base
	var n := 1
	while FileAccess.file_exists(session.folder + "statuses/" + id + ".tres") or session.statuses.any(func(d): return d.draft.id == StringName(id)):
		n += 1
		id = base + str(n)
	return id

func _fork(application: ApplyStatusEffect) -> void:
	var source := application.status
	if not source: source = EmpowermentDefinition.new() if application is GrantEmpowermentEffect else StatusDefinition.new()
	var id := _next_status_id()
	var doc := current_doc
	_confirm("Create independent status", "Create " + id + ".tres and change this application only?\nExisting AI queries and other references keep their original status.", func():
		var created := session.status_draft(source, id)
		if doc.edit(application, &"status", created.draft):
			chosen = "Status " + id
			_schedule()
	)

func _discard() -> void:
	if not session: return
	var path := session.skill.path
	if not FileAccess.file_exists(path): path = library[0].path
	_confirm("Discard drafts", "Reload from disk and discard this session's changes?", _load.bind(path), "Discard")

func _new_dialog(copy: bool) -> void:
	if copy and not session: return
	if session and session.dirty():
		_message("Save or discard the current drafts before creating another skill.")
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Duplicate skill" if copy else "New skill"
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
	name_field.placeholder_text = "Skill title"
	if copy: name_field.text = session.skill.draft.title + " Copy"
	body.add_child(name_field)
	var id := LineEdit.new()
	id.tooltip_text = "Unique lowercase identifier used for the skill and AI filenames. Use underscores between words."
	id.placeholder_text = "File ID, e.g. leeching_venom"
	id.text = name_field.text.to_snake_case()
	body.add_child(id)
	name_field.text_changed.connect(func(text): id.text = text.to_snake_case().replace(" ","_"))
	var types := ["Untyped"]
	for kind in Types.IDS: types.append(String(kind).capitalize())
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var picker := Fields.picker(body, types, 0, func(i): hint.text = Session.hint(Types.IDS[i-1] if i else &""))
	picker.tooltip_text = "Choose a starting skill type to populate compatible settings and effects."
	picker.visible = not copy
	hint.text = "Copies mechanics and AI. External assets stay linked." if copy else Session.hint(&"")
	body.add_child(hint)
	var error := Label.new()
	error.modulate = Color("ffbf83")
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(error)
	dialog.dialog_hide_on_ok = false
	dialog.confirmed.connect(func():
		var mask := 1 << (picker.selected-1) if picker.selected else 0
		var reason := start_draft(id.text, name_field.text.strip_edges(), mask, copy)
		if reason:
			error.text = reason
			content.ensure_control_visible.call_deferred(error)
		else: dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	name_field.grab_focus()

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

func _save_dialog() -> void:
	if not session or not session.dirty():
		_message("No unsaved changes.")
		return
	var paths := PackedStringArray()
	for doc in session.documents():
		if doc.problems():
			_preview()
			_message("Resolve the listed problems before saving.")
			return
		if doc.dirty(): paths.append(doc.path)
	var detached := session.detached_edits()
	if not detached:
		_confirm("Review files", "\n".join(paths) + "\n\nCatalog registration and starting availability stay unchanged.", _save.bind(paths), "Save files")
		return
	var extra := PackedStringArray()
	var problems := PackedStringArray()
	for doc in detached:
		extra.append(doc.path)
		for issue in doc.problems(): problems.append(doc.path + "  " + ", ".join(issue.paths) + "  " + issue.message)
	var dialog := ConfirmationDialog.new()
	dialog.title = "Review detached edits"
	dialog.dialog_text = ("Linked changes\n" + "\n".join(paths) + "\n\n" if paths else "")
	dialog.dialog_text += "No longer linked to this skill\n" + "\n".join(extra)
	dialog.dialog_text += "\n\nSaving these files affects other users. Cancel to undo or relink."
	if problems:
		dialog.dialog_text += "\n\nResolve before saving all\n" + "\n".join(problems)
		dialog.get_ok_button().disabled = true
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

func _save(paths: PackedStringArray, include_detached := false) -> void:
	var errors := session.save(include_detached)
	if errors:
		_message(errors[0])
		summary.clear()
		review_links.clear()
		summary.show()
		summary.custom_minimum_size.y = 118 * scale_factor
		summary.add_text("Save failed\n" + "\n".join(errors))
		summary.add_text("\nCheck the listed files and permissions. If a file changed, compare it with your draft before reopening.")
		for doc in session.documents(include_detached): _show_problems(doc,doc.problems(),doc in session.detached_edits())
		summary.scroll_to_line(0)
		return
	saved.emit(paths)
	_index()
	_render()
	if session.dirty():
		_message("Linked files saved. Detached edits remain unsaved. Review & save again or Discard to drop them.")
	else: _message("Saved " + ", ".join(paths))
