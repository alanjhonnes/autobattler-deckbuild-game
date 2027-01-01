@tool
extends RefCounted

const Graph = preload("graph.gd")
const Usage = preload("res://combat/definitions/status_usage.gd")
const Regeneration = preload("res://combat/effects/regeneration_behavior.gd")

# Stop at status boundaries. Each linked definition owns its own outgoing edges.
static func scan(root: Resource, inactive := {}) -> Dictionary:
	var result := {}
	_collect(root,"$",{},result,inactive,true)
	return result

static func _collect(node: Resource, path: String, active: Dictionary, result: Dictionary, inactive: Dictionary, enabled: bool) -> void:
	if active.has(node) or not node.get_script(): return
	active[node] = true
	for field in Graph.fields(node):
		if field == &"description_values" or (node is SkillRule and field == &"skill"): continue
		var value: Variant = node.get(field)
		var items: Array = value if value is Array else [value]
		for i in items.size():
			var child: Variant = items[i]
			if not child is Resource: continue
			var sub := path + "." + field + ("[%d]" % i if value is Array else "")
			var used := enabled and Usage.reads(node,field)
			if child is StatusDefinition and not used: inactive[sub] = true
			if child is StatusDefinition or child is ScalableParameter: result[sub] = child
			if child is StatusDefinition or child is SkillVisual or child is WeaponDefinition or child is ProfessionDefinition: continue
			_collect(child,sub,active,result,inactive,used)
	active.erase(node)

static func parameters(status: StatusDefinition) -> Dictionary:
	var result := scan(status)
	for path in result.keys():
		if not result[path] is ScalableParameter: result.erase(path)
	return result

static func validate(status: StatusDefinition, issues: Array) -> void:
	for i in status.behaviors.size():
		if status.behaviors[i] is Regeneration and status.duration <= 0:
			_error(issues,["$.duration","$.behaviors[%d]" % i],"Regeneration divides potency by the status duration. Set a positive default duration.")
	var links := parameters(status).values()
	var pattern := RegEx.create_from_string("\\{(-?[0-9]+)\\}")
	var used := {}
	for token in pattern.search_all(status.description_template):
		var index := token.get_string(1).to_int()
		if index < 0 or index >= status.description_values.size() or token.get_string(1) != str(index):
			_error(issues,["$.description_template","$.description_values"],"Bind %s to a parameter or remove the placeholder." % token.get_string())
		used[index] = true
	for i in status.description_values.size():
		var path := "$.description_values[%d]" % i
		if status.description_values[i] not in links:
			_error(issues,[path],"Binding {%d} points outside this status's active mechanics. Rebind it or remove it." % i)
		elif not used.has(i):
			_error(issues,[path,"$.description_template"],"Add {%d} to the template or remove the unused binding." % i)

static func _error(issues: Array, paths: Array, message: String) -> void:
	issues.append({"code":"status","path":paths[0],"paths":paths,"message":message})
