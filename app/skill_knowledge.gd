extends Resource

## Permanent skill IDs only. Party copy IDs never enter the collection.
signal discovered(skill: SkillDefinition)
const Store = preload("res://app/save_store.gd")
var catalog: ContentCatalog
var entries: Dictionary[StringName, SkillRule] = {}
var known: Array[StringName] = []
var unread: Array[StringName] = []
var path := ""
var save_error := false


func _init(content: ContentCatalog) -> void:
	catalog = content
	for rule in catalog.collectibles:
		entries[rule.skill.id] = rule
	known.assign(content.starting_knowledge)


func load_profile(file: String) -> void:
	path = file
	if path.is_empty():
		return
	for suffix in ["",".bak"]:
		if restore(Store.read(path+suffix)):
			return
	save()


func save() -> void:
	save_error = not Store.write(path,serialize())


func is_discovered(id: StringName) -> bool:
	return id in known


func is_new(id: StringName) -> bool:
	return id in unread


func discover(id: StringName) -> bool:
	if not entries.has(id) or is_discovered(id):
		return false
	known.append(id)
	unread.append(id)
	save()
	discovered.emit(entries[id].skill)
	return true


func mark_inspected(id: StringName) -> void:
	if is_new(id):
		unread.erase(id)
		save()


func group(skill: SkillDefinition) -> StringName:
	return skill.profession.id if skill.profession else &"Shared"


func progress(profession_id: StringName = &"") -> Vector2i:
	var count := Vector2i.ZERO
	for id in entries:
		if profession_id != &"" and group(entries[id].skill) != profession_id:
			continue
		count.y += 1
		if is_discovered(id):
			count.x += 1
	return count


func serialize() -> Dictionary:
	return {"version":1,"known":known.duplicate(),"unread":unread.duplicate()}


func restore(data: Dictionary) -> bool:
	if data.get("version") != 1 or not data.get("known") is Array or not data.get("unread") is Array:
		return false
	var found: Array[StringName] = []
	var pending: Array[StringName] = []
	for id in data.known:
		if typeof(id) not in [TYPE_STRING,TYPE_STRING_NAME] or id in found:
			return false
		if not entries.has(id): return false
		found.append(id)
	for id in data.unread:
		if typeof(id) not in [TYPE_STRING,TYPE_STRING_NAME] or id in pending:
			return false
		if id not in found: return false
		pending.append(id)
	for id in catalog.starting_knowledge:
		if id not in found: return false
	known = found
	unread = pending
	return true
