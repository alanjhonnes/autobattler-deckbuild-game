@tool
extends RefCounted

const Document = preload("document.gd")
const Graph = preload("graph.gd")
const Diagnostics = preload("diagnostics.gd")

## Save only the explicitly supplied documents. No registration or cache takeover.
## Empty result means success. A failed reload restores the previous files.
static func save(documents: Array, catalog_path := "") -> PackedStringArray:
	var errors := PackedStringArray()
	var pending := {}
	for doc: Document in documents:
		if not doc.dirty(): continue
		var path := doc.path
		if not (path.begins_with("res://") or path.begins_with("user://")) or path != path.simplify_path() or not path.ends_with(".tres"):
			errors.append("Invalid destination " + path)
		elif pending.has(path) or doc.conflicts():
			errors.append("Destination changed or specified twice: " + path)
		else:
			pending[path] = doc
			for issue in doc.problems():
				errors.append(path + " " + ", ".join(issue.paths) + " " + issue.message)
	if errors or pending.is_empty(): return errors

	if catalog_path:
		var source := ResourceLoader.load(catalog_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ContentCatalog
		if not source: return PackedStringArray(["Invalid catalog " + catalog_path])
		for error in validate_catalog(source,pending):
			errors.append("Catalog %s with %s: %s. Review the affected references." % [catalog_path,", ".join(pending.keys()),error])
		if errors: return errors

	var staged := {}
	var backups := {}
	var installed := PackedStringArray()
	var suffix := ".workbench-%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	for path: String in pending:
		var temp := path + suffix + ".tres"
		var doc: Document = pending[path]
		if FileAccess.file_exists(temp) or FileAccess.file_exists(path + suffix + ".bak"):
			errors.append("Temporary file already exists for " + path)
			break
		staged[path] = temp
		var result := ResourceSaver.save(doc.draft, temp)
		if result == OK:
			var uid := _file_uid(path) if FileAccess.file_exists(path) else ResourceUID.create_id()
			if uid != ResourceUID.INVALID_ID:
				result = ResourceSaver.set_uid(temp, uid)
				if result == OK and _file_uid(temp) != uid: result = ERR_FILE_CORRUPT
		if result != OK:
			errors.append("Could not stage %s (%s)" % [path, error_string(result)])
			break

	if not errors:
		for path: String in pending:
			if pending[path].conflicts():
				errors.append("Changed during save: " + path)
				break
			if FileAccess.file_exists(path):
				var backup := path + suffix + ".bak"
				if DirAccess.rename_absolute(path, backup) != OK:
					errors.append("Could not back up " + path)
					break
				backups[path] = backup
			if DirAccess.rename_absolute(staged[path], path) != OK:
				errors.append("Could not install " + path)
				break
			installed.append(path)

	if not errors:
		for path: String in pending:
			var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
			if not loaded or Graph.structure(loaded) != Graph.structure(pending[path].draft):
				errors.append("Resource links changed on reload: " + path)
			else:
				for issue in Diagnostics.inspect_root(loaded):
					errors.append("Validation failed after reload: %s %s %s" % [path,", ".join(issue.paths),issue.message])

	if errors:
		for path in installed:
			if DirAccess.remove_absolute(path) != OK: errors.append("Could not remove failed write " + path)
		for path in backups:
			if DirAccess.rename_absolute(backups[path], path) != OK:
				errors.append("Recover original from " + backups[path])
	else:
		for doc: Document in pending.values(): doc.mark_saved()
		for backup in backups.values():
			if DirAccess.remove_absolute(backup) != OK: push_warning("Retained backup " + backup)
	for temp in staged.values():
		if FileAccess.file_exists(temp): DirAccess.remove_absolute(temp)
	return errors

## The runtime UID cache can omit newly written or unindexed files. Read
## the actual .tres header so the staging path never changes file identity.
static func _file_uid(path: String) -> int:
	var input := FileAccess.open(path, FileAccess.READ)
	if not input: return ResourceUID.INVALID_ID
	var header := input.get_line()
	var token := ' uid="'
	if not header.contains(token): return ResourceUID.INVALID_ID
	return ResourceUID.text_to_id(header.get_slice(token, 1).get_slice('"', 0))

## Rebind references by file before validation. The catalog checks identity, so
## every occurrence of the same skill/status/rule must see the same instance.
static func validate_catalog(source: ContentCatalog, pending: Dictionary) -> PackedStringArray:
	var catalog := _project(source, pending, {}) as ContentCatalog
	return catalog.validate()

static func project(source: Resource, documents: Array) -> Resource:
	var pending := {}
	for doc: Document in documents:
		if doc.path: pending[doc.path] = doc
	return _project(source, pending, {})

static func _project(node: Resource, pending: Dictionary, memo: Dictionary) -> Resource:
	if pending.has(node.resource_path): node = pending[node.resource_path].draft
	if memo.has(node): return memo[node]
	if not node.get_script() or not node.get_script().is_tool(): return node
	var copy := node.duplicate(false)
	memo[node] = copy
	for field in Graph.fields(node):
		var value: Variant = node.get(field)
		if value is Resource:
			copy.set(field, _project(value, pending, memo))
		elif value is Array and value.get_typed_builtin() == TYPE_OBJECT:
			var items: Array = value.duplicate()
			for i in items.size():
				if items[i] is Resource: items[i] = _project(items[i], pending, memo)
			copy.set(field, items)
	return copy
