@tool
extends RefCounted

## One file per undo history. Linked files have their own documents.
## Forms read draft directly and submit edits through apply_changes only.
signal changed(revision: int)
const Graph = preload("graph.gd")
const Slots = preload("slots.gd")
const Diagnostics = preload("diagnostics.gd")

var draft: Resource
var path: String
var selection := ""
var revision := 0
var _history: Array[Dictionary] = []
var _cursor := 0
var _saved := 0
var _disk_hash := ""

func _init(source: Resource, destination := "") -> void:
	path = destination if destination else source.resource_path
	draft = source.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	if path:
		# Provide a serialization path to other drafts without claiming the cache.
		draft.set_path_cache(path)
	if not path or path != source.resource_path or not FileAccess.file_exists(path):
		_saved = -1
	else:
		_disk_hash = FileAccess.get_sha256(path)

## Reopen from disk without overwriting the editor's cached resources.
static func open(file: String):
	var source := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not source: return null
	return new(source)

func dirty() -> bool:
	return _cursor != _saved

func has_pending_edits() -> bool:
	# A fresh, untouched sidecar disappears when its creation is undone.
	return dirty() and (_disk_hash != "" or _cursor > 0)

func conflicts() -> bool:
	if not FileAccess.file_exists(path): return _disk_hash != ""
	return _disk_hash == "" or _disk_hash != FileAccess.get_sha256(path)

func mark_saved() -> void:
	_disk_hash = FileAccess.get_sha256(path)
	_saved = _cursor

func problems() -> Array[Dictionary]:
	return Diagnostics.inspect_root(draft)

func preview() -> Resource:
	return draft.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)

func insert(owner: Resource, field: StringName, child: Resource, index := -1) -> bool:
	for slot: Slots in Slots.for_owner(owner):
		if slot.field != field or not slot.accepts(owner, child): continue
		if not slot.many: return edit(owner, field, child)
		var items: Array = owner.get(field).duplicate()
		if index < -1 or index > items.size(): return false
		items.insert(items.size() if index == -1 else index, child)
		return edit(owner, field, items)
	return false

func fill_missing(owner: Resource, field: StringName, index: int, child: Resource) -> bool:
	for slot: Slots in Slots.for_owner(owner):
		if slot.field != field or not slot.many or not slot.accepts(owner,child): continue
		var items: Array = owner.get(field).duplicate()
		if index < 0 or index >= items.size() or items[index] != null: return false
		items[index] = child
		return edit(owner,field,items)
	return false

func copy_branch(source: Resource) -> Resource:
	var copy := source.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	if not (copy is SkillEffect or copy is TriggeredReaction): return copy
	var used := {}
	_collect_keys(draft,used,{})
	# Walk each detached object once. External dependencies stay linked.
	for node in Graph.owned(copy):
		if not (node is SkillEffect or node is TriggeredReaction): continue
		if not node.key: continue
		var base := String(node.key)
		var suffix := 2
		while used.has(node.key):
			node.key = StringName("%s_%d" % [base,suffix])
			suffix += 1
		used[node.key] = true
	return copy

static func _collect_keys(node: Resource, used: Dictionary, seen: Dictionary) -> void:
	if not node or seen.has(node): return
	seen[node] = true
	if node is SkillEffect or node is TriggeredReaction: used[node.key] = true
	for slot: Slots in Slots.for_owner(node):
		for child in Graph.children(node.get(slot.field)): _collect_keys(child,used,seen)

func edit(owner: Resource, field: StringName, value: Variant) -> bool:
	return apply_changes(String(field), [[owner, field, value]])

## Replace collections as a unit. Do not mutate the draft's array in place.
## Apply related changes as one command (e.g. a type and its timing).
func apply_changes(label: String, changes: Array, next_selection := selection) -> bool:
	var owned := Graph.owned(draft)
	var steps := []
	for change in changes:
		var owner: Resource = change[0]
		var field: StringName = change[1]
		if not owned.has(owner) or field not in Graph.fields(owner): return false
		var before: Variant = owner.get(field)
		var after: Variant = change[2]
		if typeof(before) != typeof(after):
			if not ((before is Resource and after == null) or (before == null and after is Resource)): return false
		# A computed getter can mask its backing value until an earlier step
		# detaches the parameter. Explicitly write that value in the same undo.
		var force_write: bool = change.size() > 3 and bool(change[3])
		if before == after and not force_write: continue
		# A subresource dragged from another cached file still belongs to
		# that file. Require a detached copy instead of adopting its identity.
		for child in Graph.children(after):
			if not child.resource_path.is_empty() and child.is_built_in(): return false
		if before is Array and not before.is_same_typed(after): return false
		if after is Array or after is Dictionary: after = after.duplicate(true)
		steps.append([owner, field, before, after])
	if steps.is_empty(): return false
	var command := { "label": label, "steps": steps, "from": selection, "to": next_selection }
	_play(command, true)
	for step in steps:
		if step[0].get(step[1]) != step[3]:
			_play(command, false)
			return false
	if Diagnostics.has_cycle(draft):
		_play(command, false)
		return false
	if _saved > _cursor: _saved = -1
	_history.resize(_cursor)
	_history.append(command)
	_cursor += 1
	_notify()
	return true

func make_unique(owner: Resource, field: StringName, index := -1) -> bool:
	var value: Variant = owner.get(field)
	if index >= 0:
		if not value is Array or index >= value.size() or not value[index] is Resource: return false
		var items: Array = value.duplicate()
		items[index] = items[index].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		return edit(owner, field, items)
	if not value is Resource: return false
	return edit(owner, field, value.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL))

func undo() -> bool:
	if _cursor == 0: return false
	_cursor -= 1
	_play(_history[_cursor], false)
	_notify()
	return true

func redo() -> bool:
	if _cursor == _history.size(): return false
	_play(_history[_cursor], true)
	_cursor += 1
	_notify()
	return true

func _play(command: Dictionary, forward: bool) -> void:
	for step in command.steps:
		step[0].set(step[1], step[3] if forward else step[2])
	selection = command.to if forward else command.from

func _notify() -> void:
	revision += 1
	changed.emit(revision)
