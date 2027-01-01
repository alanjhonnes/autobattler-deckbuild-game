@tool
extends RefCounted

const Document = preload("document.gd")
const Graph = preload("graph.gd")
const Diagnostics = preload("diagnostics.gd")
const DraftGraph = preload("projection.gd")

const Registration = preload("status_registration.gd")

## Ordinary saves never register files. A reviewed status append joins the
## same transaction and is installed last, after all referenced files.
## Empty result means success. A failed reload restores the previous files.
static func save(documents: Array, catalog_path := "", registration: Registration = null) -> PackedStringArray:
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
	if errors: return errors
	if pending and not registration:
		_collect_errors(inspect(documents),errors)
		if errors: return errors
	if registration:
		var proposal := registration.prepare(catalog_path,documents,errors)
		if not proposal: return errors
		if pending.has(catalog_path): return PackedStringArray(["Duplicate catalog destination"])
		pending[catalog_path] = proposal
	if errors or pending.is_empty(): return errors

	if catalog_path:
		var source := ResourceLoader.load(catalog_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ContentCatalog
		if not source: return PackedStringArray(["Invalid catalog " + catalog_path])
		var projected := pending.duplicate()
		if registration:
			for file in registration.selected: projected[file] = registration.candidates[file]
		for error in validate_catalog(source,projected):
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
		var is_catalog := registration != null and path == catalog_path
		var result := registration.stage(temp) if is_catalog else ResourceSaver.save(doc.draft, temp)
		if result == OK and not is_catalog:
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
		var reloaded := {}
		var disk_docs := []
		for path: String in pending:
			var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
			if not loaded or Graph.structure(loaded) != Graph.structure(pending[path].draft):
				errors.append("Resource links changed on reload: " + path)
			elif registration and path == catalog_path:
				if not loaded is ContentCatalog or _file_uid(path) != _file_uid(backups[path]):
					errors.append("Catalog identity changed on reload: " + path)
					continue
				for file in registration.selected:
					if not pending.has(file) and registration.candidates[file].conflicts():
						errors.append("Status changed during registration: " + file)
				for error in validate_catalog(loaded,{}):
					errors.append("Catalog validation failed after reload: " + error)
			else:
				reloaded[path] = loaded
		if not errors:
			for doc: Document in documents:
				var root: Resource = reloaded.get(doc.path)
				if not root: root = ResourceLoader.load(doc.path,"",ResourceLoader.CACHE_MODE_IGNORE)
				if not root:
					errors.append("Cannot reload " + doc.path)
					break
				disk_docs.append({"path":doc.path,"draft":root})
			if not errors:
				_collect_errors(DraftGraph.new(disk_docs,true).inspect(disk_docs),errors,"Validation failed after reload: ")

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

## Project all reviewed documents together, including clean consumers.
static func inspect(documents: Array) -> Dictionary:
	return DraftGraph.new(documents).inspect(documents)

static func _collect_errors(problems: Dictionary, errors: PackedStringArray, prefix := "") -> void:
	for doc in problems:
		for issue in problems[doc]:
			errors.append(prefix + doc.path + " " + ", ".join(issue.paths) + " " + issue.message)

static func validate_catalog(source: ContentCatalog, pending: Dictionary) -> PackedStringArray:
	var view := DraftGraph.new(pending.values(),true)
	var catalog := view.project(source) as ContentCatalog
	if not catalog:
		var errors := PackedStringArray()
		for owner in view.problems:
			for issue in view.problems[owner]: errors.append(issue.path + " " + issue.message)
		return errors if errors else PackedStringArray(["Invalid catalog projection"])
	return catalog.validate()

static func project(source: Resource, documents: Array) -> Resource:
	return DraftGraph.new(documents).project(source)
