@tool
extends RefCounted

## One isolated view per operation. Godot can cache external dependencies even
## when their parent was opened with CACHE_MODE_IGNORE. Resolve each external
## file once, with reviewed drafts taking precedence over the disk snapshot.
const Graph = preload("graph.gd")
const Diagnostics = preload("diagnostics.gd")

var _files := {}
var _copies := {}
var _active := {}
var _disk := false
var _owners := {}
var problems := {}

func _init(documents: Array, disk := false) -> void:
	_disk = disk
	for doc in documents:
		if doc.path: _files[doc.path.simplify_path()] = doc.draft
		_owners[doc.draft] = doc

func _problem(owner: Resource, path: String, code: String, message: String) -> void:
	var key: Variant = _owners.get(owner,owner)
	if not problems.has(key): problems[key] = []
	problems[key].append({"path":path,"paths":[path],"code":code,"message":message})

func _resolve(node: Resource) -> Resource:
	if not Graph.external(node): return node
	var file := node.resource_path.simplify_path()
	if not _files.has(file):
		# Live forms need current status definitions even when the linked
		# file isn't open. Save-time catalog checks refresh every definition.
		if (_disk or node is StatusDefinition) and file.ends_with(".tres"):
			_files[file] = ResourceLoader.load(file,"",ResourceLoader.CACHE_MODE_IGNORE) if FileAccess.file_exists(file) else null
		else:
			_files[file] = node
	return _files[file]

func _copy(node: Resource, owner: Resource, path: String) -> Resource:
	if not node.get_script() or not node.get_script().is_tool(): return node
	var source := _resolve(node)
	if not source or source.get_script() != node.get_script():
		_problem(owner,path,"missing","Missing or incompatible file " + node.resource_path)
		return null
	# Check the recursion stack before memoization. Never assemble a cycle
	# of RefCounted copies, even briefly, or pass it to gameplay validators.
	if _active.has(source):
		_problem(owner,path,"cycle","Circular reference to " + (source.resource_path if source.resource_path else str(_active[source])))
		return null
	if _copies.has(source): return _copies[source]
	if _owners.has(source):
		owner = source
		path = "$"
	_active[source] = path
	var copy := source.duplicate(false)
	_copies[source] = copy
	if _disk and Graph.external(source): copy.set_path_cache(source.resource_path)
	for field in Graph.fields(source):
		var value: Variant = source.get(field)
		if value is Resource:
			copy.set(field,_copy(value,owner,path+"."+field))
		elif value is Array and value.get_typed_builtin() == TYPE_OBJECT:
			var items: Array = value.duplicate()
			for i in items.size():
				if items[i] is Resource:
					items[i] = _copy(items[i],owner,path+"."+field+"[%d]" % i)
			copy.set(field,items)
	_active.erase(source)
	return copy

func project(source: Resource) -> Resource:
	var result := _copy(source,source,"$")
	return null if problems else result

func inspect(documents: Array) -> Dictionary:
	var roots := {}
	var ids := {}
	for doc in documents:
		roots[doc] = _copy(doc.draft,doc.draft,"$")
	if problems: return problems
	for doc in documents:
		var root: Resource = roots[doc]
		var issues := Diagnostics.inspect_root(root)
		if issues: problems[doc] = issues
		if root is StatusDefinition and root.id:
			if not ids.has(root.id): ids[root.id] = []
			ids[root.id].append(doc)
	for id in ids:
		if ids[id].size() < 2: continue
		var files := PackedStringArray()
		for doc in ids[id]: files.append(doc.path)
		for doc in ids[id]:
			_problem(doc.draft,"$.id","duplicate","Duplicate status ID '%s' in %s. Fork or relink one definition." % [id,", ".join(files)])
	return problems
