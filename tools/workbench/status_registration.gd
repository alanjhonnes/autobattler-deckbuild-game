@tool
extends RefCounted

## One review of linked files. Registration is append-only and never a side
## effect of saving a document. The catalog itself is not a general edit target.
const Document = preload("document.gd")
const Links = preload("status_links.gd")
const Graph = preload("graph.gd")
const DraftGraph = preload("projection.gd")

var candidates := {} # path -> current document or saved status
var users := {}
var selected := PackedStringArray()
var writes := PackedStringArray()
var errors := PackedStringArray()
var _revisions := {}
var _catalog: Document
var _registered := {}
var _dependencies := {}

func _init(path: String, documents: Array) -> void:
	_catalog = Document.open(path)
	if not _catalog or not _catalog.draft is ContentCatalog:
		errors.append("Cannot open catalog " + path)
		return
	for status in _catalog.draft.statuses:
		if not status: continue
		var current: StatusDefinition = status
		if Graph.external(status):
			current = ResourceLoader.load(status.resource_path,"",ResourceLoader.CACHE_MODE_IGNORE) as StatusDefinition
		if not current:
			errors.append("Cannot read registered status " + status.resource_path)
			continue
		_registered[status.resource_path] = current.id
	var queue := documents.duplicate()
	for doc: Document in documents:
		_revisions[doc] = doc.revision
		if doc.dirty(): writes.append(doc.path)
		if doc.draft is StatusDefinition and not _registered.has(doc.path):
			candidates[doc.path] = doc
	var cursor := 0
	while cursor < queue.size():
		var doc: Document = queue[cursor]
		cursor += 1
		if not (doc.draft is SkillDefinition or doc.draft is StatusDefinition or doc.draft is SkillRule): continue
		var inactive := {}
		var links := Links.scan(doc.draft,inactive)
		for location in links:
			var status := links[location] as StatusDefinition
			if not status or _registered.has(status.resource_path): continue
			var file := status.resource_path
			var used := not inactive.has(location)
			if not Graph.external(status):
				if used: errors.append("%s %s needs an external status file. Fork it first." % [doc.path,location])
				continue
			if not users.has(file): users[file] = []
			users[file].append(("Active" if used else "Inactive") + "   " + doc.path + "  " + location)
			if used and doc.draft is StatusDefinition:
				if not _dependencies.has(doc.path): _dependencies[doc.path] = []
				if file not in _dependencies[doc.path]: _dependencies[doc.path].append(file)
			if candidates.has(file): continue
			var saved: Document = Document.open(file) if FileAccess.file_exists(file) else null
			if not saved or not saved.draft is StatusDefinition:
				errors.append("Cannot open referenced status " + file)
				continue
			candidates[file] = saved
			queue.append(saved)

func selection_errors() -> PackedStringArray:
	var issues := PackedStringArray()
	if not selected: issues.append("Select at least one status to register.")
	var ids := _registered.values()
	for file in selected:
		var doc: Document = candidates.get(file)
		if not doc or doc.path != file or not Graph.external(doc.draft) or doc.draft.resource_path != file or not file.begins_with("res://") or not file.ends_with(".tres"):
			issues.append("Not an unregistered external status: " + file)
			continue
		if doc.draft.id in ids:
			issues.append("Duplicate status ID '%s' in %s" % [doc.draft.id,file])
		ids.append(doc.draft.id)
		for dependency in _dependencies.get(file,[]):
			if dependency not in selected:
				issues.append("Also select %s required by %s." % [dependency,file])
	return issues

func prepare(path: String, documents: Array, failures: PackedStringArray) -> Document:
	failures.append_array(errors)
	if failures: return null
	if path != _catalog.path or _catalog.conflicts():
		failures.append("Catalog changed since review. Reopen registration for " + path)
		return null
	failures.append_array(selection_errors())
	if failures: return null
	if documents.size() != _revisions.size():
		failures.append("Linked files changed. Review registration again.")
		return null
	for doc: Document in documents:
		if _revisions.get(doc,-1) != doc.revision or doc.conflicts() or doc.dirty() != writes.has(doc.path):
			failures.append("Changed since review: " + doc.path)
	var statuses: Array[StatusDefinition] = _catalog.draft.statuses.duplicate()
	var batch := documents.duplicate()
	for file in selected:
		var doc: Document = candidates[file]
		if doc.conflicts(): failures.append("Status changed since review: " + file)
		if doc not in batch: batch.append(doc)
		statuses.append(doc.draft)
	var issues := DraftGraph.new(batch).inspect(batch)
	for doc in issues:
		for issue in issues[doc]:
			failures.append("%s %s %s" % [doc.path,", ".join(issue.paths),issue.message])
	if failures: return null
	# Build a fresh proposal on each attempt, including retries after rollback.
	var proposal := Document.new(_catalog.draft)
	if not proposal.edit(proposal.draft,&"statuses",statuses):
		failures.append("Could not append the reviewed statuses to " + path)
		return null
	return proposal

## ResourceSaver renumbers the hand-named external IDs in this catalog.
## Preserve all other bytes and fail closed on unfamiliar .tres layouts.
func stage(temp: String) -> Error:
	if _catalog.conflicts(): return ERR_BUSY
	var text := FileAccess.get_file_as_string(_catalog.path)
	var newline := "\r\n" if "\r\n" in text else "\n"
	var root := text.find(newline+"[resource]"+newline)
	if root < 0: return ERR_FILE_UNRECOGNIZED
	var pattern := RegEx.create_from_string('(?m)^statuses = Array\\[ExtResource\\("[^"]+"\\)\\]\\(\\[([^\\r\\n]*)\\]\\)\\r?$')
	var line := pattern.search(text,root)
	if not line: return ERR_FILE_UNRECOGNIZED
	var declarations := ""
	var entries := PackedStringArray()
	for file in selected:
		var id := "statuses_" + String(candidates[file].draft.id).validate_node_name()
		var base := id
		var suffix := 1
		while ('id=' + var_to_str(id)) in text or ('id=' + var_to_str(id)) in declarations:
			suffix += 1
			id = base + "_" + str(suffix)
		declarations += '[ext_resource type="Resource" path=%s id=%s]' % [var_to_str(file),var_to_str(id)] + newline
		entries.append("ExtResource(%s)" % var_to_str(id))
	var prefix := ", " if line.get_string(1).strip_edges() else ""
	text = text.insert(line.get_end(1),prefix + ", ".join(entries))
	var first := text.find("[ext_resource ")
	if first < 0 or first > root: return ERR_FILE_UNRECOGNIZED
	text = text.insert(first,declarations)
	var output := FileAccess.open(temp,FileAccess.WRITE)
	if not output: return FileAccess.get_open_error()
	var ok := output.store_string(text)
	output.close()
	return OK if ok else ERR_FILE_CANT_WRITE
