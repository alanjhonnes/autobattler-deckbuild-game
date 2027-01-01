@tool
extends RefCounted

const Graph = preload("graph.gd")
const Store = preload("store.gd")

# Walk the projected catalog once, retaining reverse edges so indirect users
# (including AI rules, passives, units and encounters) are reported too.
static func _index(node: Resource, parents: Dictionary) -> void:
	if parents.has(node): return
	parents[node] = []
	if not node.get_script() or node is SkillVisual or node is VisualPhase: return
	for field in Graph.fields(node):
		for child in Graph.children(node.get(field)):
			_index(child,parents)
			parents[child].append(node)

# Compare serialized settings by occurrence, including nested reaction payloads.
static func _settings(node: Resource, values: Dictionary, path := "", ancestors := []) -> void:
	if node in ancestors: return
	for field in Graph.fields(node):
		if field in [&"resource_name",&"resource_local_to_scene",&"id"]: continue
		var key := path + String(field).capitalize()
		var value: Variant = node.get(field)
		var children := Graph.children(value)
		if children.is_empty():
			if value != null: values[key] = str(value)
			continue
		for i in children.size():
			var child := children[i]
			var sub := key + (" %d" % (i+1) if value is Array else "")
			if Graph.external(child): values[sub] = child.resource_path
			elif child.get_script():
				values[sub] = child.get_script().resource_path.get_file().get_basename().capitalize()
				_settings(child,values,sub + " → ",ancestors + [node])

static func report(catalog: ContentCatalog, docs: Array) -> String:
	var changed := {}
	for doc in docs:
		if doc.dirty() and doc.draft is StatusDefinition: changed[doc.path] = doc
	if not changed: return ""
	var view := Store.DraftGraph.new(docs,true)
	var projected := view.project(catalog) as ContentCatalog
	if not projected: return "Catalog projection failed. Resolve missing files or circular references."
	var parents := {}
	_index(projected,parents)
	var lines := PackedStringArray(["Registered consumers (including indirect and preserved references)"])
	for path in changed:
		var status: StatusDefinition = changed[path].draft
		var old := ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as StatusDefinition if FileAccess.file_exists(path) else null
		lines.append(path.get_file() + "  ·  " + (String(old.id) + " → " if old and old.id != status.id else "") + String(status.id))
		if old:
			var before := {}
			var after := {}
			_settings(old,before)
			_settings(status,after)
			var keys := before.duplicate()
			keys.merge(after)
			for key in keys:
				if before.get(key) != after.get(key):
					lines.append("  %s   %s → %s" % [key,before.get(key,"—"),after.get(key,"—")])
		var queue := []
		for node in parents:
			if node is StatusDefinition and node.resource_path == path: queue.append(node)
		var users := PackedStringArray()
		var seen := {}
		while queue:
			var item: Resource = queue.pop_back()
			if seen.has(item): continue
			seen[item] = true
			if Graph.external(item) and item.resource_path != path:
				users.append(item.resource_path.trim_prefix("res://content/"))
			for parent in parents[item]:
				if parent != projected: queue.append(parent)
		users.sort()
		lines.append("  " + (", ".join(users) if users else "No registered consumers"))
	var errors := projected.validate()
	lines.append("Catalog validation before registration\n" + "\n".join(errors) if errors else "Catalog validation passed")
	return "\n".join(lines)

static func rename_problem(doc: Store.Document, id: String, choices: Array, catalog: ContentCatalog, docs: Array) -> String:
	if not id.is_valid_ascii_identifier() or id.begins_with("_"): return "Use letters, digits and underscores, starting with a letter."
	if id == String(doc.draft.id): return "Choose a different ID."
	for other in choices + catalog.statuses:
		if other and other.resource_path != doc.path and String(other.id) == id: return "ID already used by " + other.resource_path
	var proposal := Store.Document.new(doc.draft,doc.path)
	proposal.draft.id = StringName(id)
	var pending := {doc.path:proposal}
	for linked in docs:
		if linked != doc: pending[linked.path] = linked
	return "\n".join(Store.validate_catalog(catalog,pending))
