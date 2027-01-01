@tool
extends RefCounted

## Only follow serialized fields. Runtime caches, aliases exposed by getters and
## script resources must never become editable descendants.
static func fields(node: Resource) -> Array[StringName]:
	var names: Array[StringName] = []
	for info in node.get_property_list():
		if info.usage & PROPERTY_USAGE_STORAGE and info.name != "script":
			names.append(info.name)
	return names

static func external(node: Resource) -> bool:
	return not node.resource_path.is_empty() and not node.is_built_in()

static func owned(root: Resource) -> Dictionary:
	var result := {}
	_collect(root, result)
	return result

static func _collect(node: Resource, found: Dictionary) -> void:
	if found.has(node): return
	found[node] = true
	for field in fields(node):
		for child in children(node.get(field)):
			if child.resource_path.is_empty(): _collect(child, found)

static func children(value: Variant) -> Array[Resource]:
	var result: Array[Resource] = []
	if value is Resource:
		result.append(value)
	elif value is Array or value is Dictionary:
		for item in value.values() if value is Dictionary else value:
			if item is Resource: result.append(item)
	return result

## Serialize the shape of the local graph independently of generated subresource
## names. Repeated references and external links must survive a save exactly.
static func structure(root: Resource) -> Array:
	var rows := []
	_visit(root, {}, rows)
	return rows

static func _visit(node: Resource, seen: Dictionary, rows: Array) -> void:
	seen[node] = seen.size()
	rows.append(node.get_script().resource_path if node.get_script() else node.get_class())
	for field in fields(node):
		var value: Variant = node.get(field)
		var links := children(value)
		if links.is_empty(): continue
		rows.append([seen[node], field, links.size()])
		for child in links:
			if external(child):
				rows.append(child.resource_path)
			elif seen.has(child):
				rows.append(seen[child])
			else:
				_visit(child, seen, rows)
