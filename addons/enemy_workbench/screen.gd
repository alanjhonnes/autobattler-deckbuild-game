@tool
extends VBoxContainer

const VariantFile = preload("res://combat/definitions/enemy_variant.gd")
const Store = preload("res://tools/workbench/store.gd")
const Document = Store.Document
const Fields = preload("res://addons/skill_workbench/fields.gd")
const CATALOG = "res://content/catalog.tres"
const DIR = "res://content/enemies/"
const MODES = ["Inherit","Replace","Add","Multiply"]
signal saved(paths: PackedStringArray)
signal open_asset(asset: Resource)

var records := {}
var assets := {}
var users := {}
var active: Document
var variant: VariantFile
var local: CombatantDefinition
var unit: CombatantDefinition
var parent: CombatantDefinition
var search := LineEdit.new()
var list := Fields.new()
var form := Fields.new()
var preview := Fields.new()
var message := Label.new()
var section := 0
var scroll: ScrollContainer
var folder := DIR
var conditions := []
var pending := false

func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var bar := HFlowContainer.new()
	add_child(bar)
	for action in ["New enemy","New variant","Duplicate","Make independent"]:
		Fields.button(bar,action,_prompt.bind(action))
	Fields.button(bar,"Undo",func(): if active: active.undo())
	Fields.button(bar,"Redo",func(): if active: active.redo())
	Fields.button(bar,"Discard",_discard)
	Fields.button(bar,"Reload",reload)
	Fields.button(bar,"Review & save",review)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 215
	split.add_child(left)
	left.add_child(search)
	search.placeholder_text = "Search enemies or abilities"
	search.text_changed.connect(func(_s): _library())
	_pane(left,list,210)
	var right := HSplitContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(right)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_child(middle)
	var tabs := TabBar.new()
	middle.add_child(tabs)
	for title in ["Overview","Attributes","Equipment & look","Abilities & AI"]: tabs.add_tab(title)
	tabs.tab_changed.connect(func(i): section = i; scroll.scroll_vertical = 0; refresh())
	scroll = _pane(middle,form,390)
	_pane(right,preview,260)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	form.notice.connect(_notice)
	form.refresh.connect(_schedule)
	form.edit_status.connect(func(status): open_asset.emit(status))
	form.fork_status.connect(func(_owner,_field): _notice("Create or fork statuses in Skills, then reload and select the saved status here."))
	for file in DirAccess.get_files_at("res://combat/ai"):
		if not file.ends_with(".gd"): continue
		var script: Script = load("res://combat/ai/"+file)
		if script.get_base_script() == AICondition: conditions.append(script)
	reload()

func _pane(box: Control, body: Control, width: int) -> ScrollContainer:
	var pane := ScrollContainer.new()
	pane.size_flags_vertical = SIZE_EXPAND_FILL
	pane.custom_minimum_size.x = width
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(pane)
	pane.add_child(body)
	return pane

func _notice(text: String) -> void:
	message.text = text

func dirty() -> bool:
	return records.values().any(func(d): return d.dirty())

func _track(doc: Document) -> void:
	records[doc.path] = doc
	doc.changed.connect(_schedule)

func reload() -> void:
	if dirty():
		_notice("Save or discard outstanding drafts before reloading.")
		return
	var previous := active.path if active else ""
	records.clear()
	users.clear()
	for dir in ["units","enemies","weapons","actors","passives","skills","ai","statuses","professions","visuals","encounters"]:
		assets[dir] = []
		var path: String = "res://content/"+dir+"/"
		for file in DirAccess.get_files_at(path):
			if not file.ends_with(".tres"): continue
			var item := ResourceLoader.load(path+file,"",ResourceLoader.CACHE_MODE_IGNORE)
			if not item: continue
			item.set_path_cache(path+file)
			if item is VariantFile or (item is CombatantDefinition and not item.primary):
				_track(Document.new(item,path+file))
			elif item is EncounterDefinition:
				for enemy in item.enemies:
					if not enemy: continue
					var key: String = enemy.resource_path
					if not users.has(key): users[key] = []
					if item.title not in users[key]: users[key].append(item.title)
			else:
				assets[dir].append(item)
	assets.attributes = []
	for job in assets.professions:
		for attr in job.attributes:
			if attr not in assets.attributes: assets.attributes.append(attr)
	_index_modes()
	select_file(previous if previous in records else records.keys().front())

func _index_modes() -> void:
	const Region = preload("res://content/story/greenvale.gd")
	const Expedition = preload("res://expedition/encounters.gd")
	for kind in Region.ENEMIES:
		var path: String = Region.ENEMIES[kind].resource_path
		if not users.has(path): users[path] = []
		for site in Region.ENCOUNTERS:
			for mission in Region.ENCOUNTERS[site].values():
				var waves: Array = mission.get("waves",Region.SITES[site].waves)
				if waves.any(func(group): return kind in group):
					users[path].append("Story • "+mission.name)
		if kind == "escort": users[path].append("Story • Find the scout (alternate)")
		if Region.ENEMIES[kind] in [Expedition.ESCORT,Expedition.WARDEN,Expedition.BURROWER,Expedition.GUARD]:
			users[path].append("Expedition template")

func _parent(file: VariantFile) -> CombatantDefinition:
	if not file.base or file.base.resource_path not in records: return null
	return records[file.base.resource_path].draft as CombatantDefinition

func effective(doc: Document) -> CombatantDefinition:
	if doc.draft is VariantFile: return doc.draft.resolve(_parent(doc.draft))
	return doc.draft

func select_file(path: String) -> void:
	active = records[path]
	scroll.scroll_vertical = 0
	_notice("")
	refresh()

func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _library() -> void:
	_clear(list)
	for path in records:
		if records[path].draft is VariantFile: continue
		_entry(records[path],false)
		for doc in records.values():
			if doc.draft is VariantFile and _parent(doc.draft) == records[path].draft: _entry(doc,true)
	for doc in records.values():
		if doc.draft is VariantFile and not _parent(doc.draft): _entry(doc,true)

func _entry(doc: Document, child: bool) -> void:
	var item := effective(doc)
	if not item: item = doc.draft.local
	var words := [item.title,item.id,item.weapon.resource_path if item.weapon else ""]
	for field in VariantFile.META: words.append(item.get(field))
	for rule in item.priorities:
		if rule and rule.skill: words.append(rule.skill.title)
	if item.basic_attack: words.append(item.basic_attack.title)
	if search.text and " ".join(words).findn(search.text) < 0: return
	var title := ("    ↳ " if child else "") + item.title
	if item.archived: title += " (archived)"
	if doc.dirty(): title += " *"
	var button := Fields.button(list,title,select_file.bind(doc.path))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = doc.path
	button.toggle_mode = true
	button.button_pressed = active == doc

func _schedule(_revision := 0) -> void:
	if pending: return
	pending = true
	refresh.call_deferred()

func refresh() -> void:
	pending = false
	var y := scroll.scroll_vertical
	_clear(form)
	_clear(preview)
	_library()
	variant = active.draft as VariantFile
	parent = _parent(variant) if variant else null
	local = variant.local if variant else active.draft
	unit = effective(active)
	form.heading(local.title+"   /   "+String(local.id))
	form.doc = active
	if not unit:
		form.note("Missing base. Restore its file and reload.")
		return
	if parent: form.note("Inherits from "+parent.title+" • Reset restores the base value.")
	match section:
		0: _overview()
		1: _attributes()
		2: _equipment()
		3: _abilities()
	_summary()
	scroll.set_deferred("scroll_vertical",y)

func _edit(value: Variant, owner: Resource, field: String) -> void:
	if not active.edit(owner,field,value) and owner.get(field) != value: _notice("Cannot edit "+field)

func _override(field: String, value: Variant, reset := false) -> void:
	var changes := [[local,field,value]]
	if variant:
		var mask := variant.overrides.duplicate()
		if field in mask: mask.remove_at(mask.find(field))
		if not reset: mask.append(field)
		changes.append([variant,"overrides",mask])
	active.apply_changes(field,changes)

func _reset(row: Control, field: String, blank: Variant) -> void:
	if variant and field in variant.overrides:
		Fields.button(row,"Reset",_override.bind(field,blank,true))

func _overview() -> void:
	form._text(form.row("Name"),local.title,_edit.bind(local,"title"))
	for field in VariantFile.META:
		var row := form.row(field.capitalize())
		form._text(row,unit.get(field),func(value): _override(field,value))
		_reset(row,field,"")
		Fields.explain(row,"Library metadata. Does not change targeting, story text or generation.")
	form.note(active.path)
	form.note("Archived" if local.archived else "Registered in the enemy library on save.")
	Fields.button(form,"Restore" if local.archived else "Archive",_edit.bind(not local.archived,local,"archived")).tooltip_text = "Exclude from enemy library lookup. Existing direct references still work."

func _number(value: float, field: String, mode: String) -> void:
	var nums := variant.numbers.duplicate()
	if mode == "Inherit": nums.erase(field)
	else: nums[field] = [mode,value]
	_edit(nums,variant,"numbers")

func _attributes() -> void:
	for field in VariantFile.STATS:
		var row := form.row(field.capitalize())
		if variant:
			var spec: Array = variant.numbers.get(field,["Inherit",parent.get(field)])
			Fields.picker(row,MODES,MODES.find(spec[0]),["Follow base changes.","Use a fixed value.","Add to the base value.","Scale the base. 1.5 gives 150%."],func(i):
				_number([0,parent.get(field),0,1][i],field,MODES[i]))
			if spec[0] != "Inherit":
				form._text(row,float(spec[1]),_number.bind(field,spec[0]))
				Fields.button(row,"Reset",_number.bind(0,field,"Inherit"))
		else:
			form._text(row,local.get(field),_edit.bind(local,field))
		Fields.explain(row,{"attack_speed":"Positive weapon speed multiplier.","cast_speed":"Positive casting speed multiplier.","regeneration":"Energy regenerated per second.","armor":"Nonnegative armor points."}.get(field,"Maximum points. Integer results round after modifiers."))

func _choose(row: Control, pool: Array, current: Resource, callback: Callable, empty := "Choose…") -> void:
	var names := [empty]
	var hints := [empty]
	var selected := 0
	for item in pool:
		var label: String = item.resource_path.get_file().get_basename()
		if "title" in item: label = item.title+"  ·  "+label
		names.append(label)
		hints.append(item.resource_path)
		if current and current.resource_path == item.resource_path: selected = names.size()-1
	var picker := Fields.picker(row,names,selected,hints,func(i): callback.call(pool[i-1] if i else null))
	picker.get_popup().allow_search = true

func _link(field: String, pool: Array) -> void:
	var row := form.row(field.capitalize())
	var item: Resource = unit.get(field)
	var empty := "None" if field in ["passive","basic_visual"] else "Required"
	if item and item.is_built_in(): empty = "Local copy"
	_choose(row,pool,item,func(value): _override(field,value),empty)
	_reset(row,field,null)
	if item is SkillDefinition: Fields.button(row,"Skills ↗",open_asset.emit.bind(item))

func _equipment() -> void:
	_link("weapon",assets.weapons)
	if unit.weapon and not active.path.begins_with("res://content/units/"):
		if local.weapon and local.weapon.is_built_in():
			for field in ["attack_damage","attack_time"]:
				var row := form.row(field.capitalize())
				form._text(row,local.weapon.get(field),_edit.bind(local.weapon,field))
				Fields.explain(row,"Positive damage points per attack." if field == "attack_damage" else "Seconds per attack before speed modifiers.")
		else:
			Fields.button(form,"Make local weapon copy",_copy_link.bind("weapon"))
	_link("appearance",assets.actors)
	if local.appearance and local.appearance.is_built_in():
		var tint := ColorPickerButton.new()
		tint.color = local.appearance.tint
		tint.custom_minimum_size.x = 100
		tint.popup_closed.connect(func(): _edit(tint.color,local.appearance,"tint"))
		form.row("Actor tint").add_child(tint)
	elif unit.appearance:
		Fields.button(form,"Customize actor tint",_copy_link.bind("appearance"))
	_link("passive",assets.passives)
	_link("basic_visual",assets.visuals)
	form.note("Shared equipment and artwork stay linked. Edit the selection here without changing other users.")
	if unit.weapon: form.note("%s damage every %s s before speed modifiers" % [unit.attack,unit.weapon.attack_time])

func _copy_link(field: String) -> void:
	_override(field,unit.get(field).duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))


func _abilities() -> void:
	_link("basic_attack",assets.skills)
	form.note("First ready priority with a valid target wins. Basic attack is checked last.")
	var keys := VariantFile.keys(unit)
	for i in keys.size():
		var key := keys[i]
		var rule := unit.priorities[i]
		var row := form.row("%d. %s" % [i+1,rule.skill.title if rule and rule.skill else "Missing skill"])
		if i: Fields.button(row,"↑",_move.bind(i,-1))
		if i+1 < keys.size(): Fields.button(row,"↓",_move.bind(i,1))
		Fields.button(row,"Remove",_slot.bind(null,key,true))
		if variant and key in VariantFile.keys(parent) and key in VariantFile.keys(local):
			Fields.button(row,"Reset",_slot.bind(null,key))
		if not rule or not rule.skill: continue
		Fields.button(row,"Skills ↗",open_asset.emit.bind(rule.skill))
		form.note("%s energy  •  %s s cooldown  •  %s" % [rule.skill.energy_cost,rule.skill.cooldown,rule.skill.resource_path.get_file()])
		_choose(form.row("Replace"),assets.skills,rule.skill,_skill.bind(key))
		var index := VariantFile.keys(local).find(key)
		if index < 0 or not local.priorities[index].resource_path.is_empty():
			form.note("Inherited AI" if index < 0 else "Shared AI • "+rule.resource_path)
			Fields.button(form,"Customize AI",_slot.bind(rule.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL),key))
		else:
			var own := local.priorities[index]
			form.show_node(active,own,assets)
			_ai(own,"conditions",conditions)
			_ai(own,"rankings",[TargetRanking])
	_choose(form.row("Add priority"),assets.skills,null,_skill.bind(""))
	if variant:
		if variant.order: Fields.button(form,"Restore base order",_edit.bind(PackedStringArray(),variant,"order"))
		for key in variant.removed:
			var index := VariantFile.keys(parent).find(key)
			if index >= 0: Fields.button(form,"Restore "+parent.priorities[index].skill.title,_slot.bind(null,key))

func _skill(skill: SkillDefinition, key: String) -> void:
	if not skill: return
	var rule := SkillRule.new()
	rule.skill = skill
	for preset in assets.ai:
		if preset is SkillRule and preset.skill and preset.skill.resource_path == skill.resource_path:
			rule = preset
			break
	_slot(rule,key if key else Resource.generate_scene_unique_id())

func _slot(rule: SkillRule, key: String, remove := false) -> void:
	var ids := VariantFile.keys(local)
	var rules := local.priorities.duplicate()
	var i := ids.find(key)
	if rule:
		if i < 0:
			ids.append(key)
			rules.append(rule)
		else: rules[i] = rule
	elif i >= 0:
		ids.remove_at(i)
		rules.remove_at(i)
	var changes := [[local,"slot_keys",ids],[local,"priorities",rules]]
	if variant:
		var hidden := variant.removed.duplicate()
		if key in hidden: hidden.remove_at(hidden.find(key))
		if remove and key in VariantFile.keys(parent): hidden.append(key)
		changes.append([variant,"removed",hidden])
	active.apply_changes("Edit priority",changes)

func _move(i: int, delta: int) -> void:
	var keys := VariantFile.keys(unit)
	var temp := keys[i]
	keys[i] = keys[i+delta]
	keys[i+delta] = temp
	if variant: _edit(keys,variant,"order")
	else:
		var rules := local.priorities.duplicate()
		rules.insert(i+delta,rules.pop_at(i))
		active.apply_changes("Move priority",[[local,"slot_keys",keys],[local,"priorities",rules]])

func _ai(rule: SkillRule, field: String, scripts: Array) -> void:
	var choices := ["Add…"]
	var hints := ["Conditions must all pass. Rankings break ties in order."]
	for script in scripts:
		choices.append(script.resource_path.get_file().get_basename().capitalize())
		hints.append(script.resource_path)
	var items: Array = rule.get(field)
	Fields.picker(form.row(field.capitalize()),choices,0,hints,func(i):
		if i: form._append(rule,field,items,scripts[i-1].new()))
	for i in items.size():
		var row := form.row(items[i].get_script().resource_path.get_file().get_basename().capitalize())
		if i: Fields.button(row,"↑",form._move_entry.bind(rule,field,items,i,-1))
		if i+1 < items.size(): Fields.button(row,"↓",form._move_entry.bind(rule,field,items,i,1))
		var copy := items.duplicate()
		copy.remove_at(i)
		Fields.button(row,"Remove",_edit.bind(copy,rule,field))
		form.show_node(active,items[i],assets)

func _summary() -> void:
	preview.heading("Effective values")
	if parent: preview.note("Base → variant")
	for field in VariantFile.STATS:
		var from := str(parent.get(field))+" → " if parent else ""
		preview.note(field.capitalize()+"   "+from+str(unit.get(field)))
	if unit.weapon: preview.note("Attack   "+str(unit.attack))
	if unit.appearance:
		preview.note("Actor   "+ActorProfile.Shape.keys()[unit.appearance.shape].capitalize())
		var color := ColorRect.new()
		color.custom_minimum_size.y = 10
		color.color = unit.appearance.tint
		preview.add_child(color)
	preview.heading("Automatic priority")
	for rule in unit.priorities:
		if not rule or not rule.skill: continue
		preview.note(rule.skill.title+" • "+str(rule.conditions.size())+" conditions")
		if rule.manual_only: preview.note("Manual only • skipped by AI")
		if rule.skill.energy_cost > unit.max_energy: preview.note("Base energy cost exceeds capacity.")
	if unit.basic_attack: preview.note("Fallback   "+unit.basic_attack.title)
	preview.heading("References")
	preview.note(_impact(active))
	var issues := problems()
	preview.heading("Ready to save" if not issues else "Fix before saving")
	for problem in issues: preview.note(problem)

func _impact(doc: Document) -> String:
	var refs: Array = users.get(doc.path,[]).duplicate()
	for other in records.values():
		if other.draft is VariantFile and _parent(other.draft) == doc.draft:
			var child := effective(other)
			refs.append("%s • %d HP" % [child.title,child.max_health])
	return ", ".join(refs) if refs else "No known encounters or derived variants."

func problems() -> PackedStringArray:
	var result := PackedStringArray()
	var ids := {}
	for doc in records.values():
		var item := effective(doc)
		if not item:
			result.append(doc.path+" • missing base")
			continue
		if ids.has(item.id): result.append("Duplicate ID "+String(item.id))
		ids[item.id] = true
		for issue in Document.Diagnostics.inspect_root(item):
			result.append(item.title+" • "+issue.message)
	return result

func create(action: String, id: String) -> bool:
	var path := folder+id+".tres"
	for doc in records.values():
		var existing := effective(doc)
		if existing and String(existing.id).nocasecmp_to(id) == 0:
			_notice("ID already used by "+existing.title)
			return false
	if not id.is_valid_ascii_identifier() or id != id.to_lower() or path in records or FileAccess.file_exists(path):
		_notice("Choose an unused lowercase ID with letters, digits and underscores.")
		return false
	var source: Resource
	match action:
		"New variant":
			if variant or not FileAccess.file_exists(active.path):
				_notice("Select a saved base enemy first.")
				return false
			source = VariantFile.new()
			source.base = ResourceLoader.load(active.path,"",ResourceLoader.CACHE_MODE_IGNORE)
			source.base.set_path_cache(active.path)
		"Duplicate": source = active.draft.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		"Make independent":
			if not variant or not unit:
				_notice("Select a variant to create a standalone copy.")
				return false
			source = unit.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		_:
			source = CombatantDefinition.new()
			source.weapon = load("res://content/weapons/guard.tres")
			source.appearance = load("res://content/actors/escort.tres")
			source.basic_attack = load("res://content/skills/raid.tres")
	var identity: CombatantDefinition = source.local if source is VariantFile else source
	identity.id = StringName(id)
	identity.title = id.capitalize()
	identity.archived = false
	_track(Document.new(source,path))
	search.clear()
	select_file(path)
	return true

func _prompt(action: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = action
	var input := LineEdit.new()
	input.placeholder_text = "Unique lowercase ID"
	input.custom_minimum_size.x = 360
	dialog.add_child(input)
	add_child(dialog)
	dialog.register_text_enter(input)
	dialog.confirmed.connect(func(): create(action,input.text.strip_edges()))
	dialog.visibility_changed.connect(func(): if not dialog.visible: dialog.queue_free())
	dialog.popup_centered()
	input.grab_focus()

func _confirm(title: String, body: String, callback: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	add_child(dialog)
	dialog.title = title
	dialog.dialog_text = body
	dialog.confirmed.connect(callback)
	dialog.visibility_changed.connect(func(): if not dialog.visible: dialog.queue_free())
	dialog.popup_centered()

func _discard() -> void:
	if not active.dirty(): return
	_confirm("Discard changes?",active.path,func():
		var path := active.path
		records.erase(path)
		if FileAccess.file_exists(path): _track(Document.open(path))
		select_file(path if path in records else records.keys().front()))

func review() -> void:
	if not dirty():
		_notice("No changes to save.")
		return
	var lines := PackedStringArray()
	for doc in records.values():
		if doc.dirty(): lines.append(doc.path+"\n"+_impact(doc))
	_confirm("Save all enemy drafts?", "\n\n".join(lines),save_all)

func save_all() -> bool:
	var errors := problems()
	var paths := PackedStringArray()
	for doc in records.values():
		if doc.dirty(): paths.append(doc.path)
	if not errors: errors = Store.save(records.values(),CATALOG)
	if errors:
		_notice("\n".join(errors.slice(0,3)))
		return false
	saved.emit(paths)
	refresh()
	_notice("Saved "+", ".join(paths))
	return true
