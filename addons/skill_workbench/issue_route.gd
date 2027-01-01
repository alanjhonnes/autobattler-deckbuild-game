@tool
extends RefCounted

const Fields = preload("fields.gd")
const Session = preload("session.gd")
const Visuals = preload("visuals.gd")
const Doc = Session.Document

var target: Doc
var outline := ""
var field := &""
var focus := -1
var index := -1
var response := -1
var requested := ""
var labels := PackedStringArray()
var shared := ""
var fallback := ""
var file := ""
var path := ""

# Find the editable surface for an explicitly opened visual sidecar. The same
# phase may be reachable from multiple profiles. Prefer the active profile.
static func _prefix(session: Session, owner: Doc, draft: Resource) -> String:
	if not (owner.draft is SkillDefinition or owner.draft is StatusDefinition): return ""
	for property in ["visual","empowered_visual"]:
		if not property in owner.draft: continue
		var style := session.resolve(owner.draft.get(property)) as SkillVisual
		if not style: continue
		if style == draft: return property
		for slot in Visuals.SLOTS:
			if session.resolve(style.get(slot)) == draft: return property + "." + slot
		for i in style.cues.size():
			if not style.cues[i]: continue
			var cue_style := session.resolve(style.cues[i].visual) as SkillVisual
			if not cue_style: continue
			var sub: String = property + ".cues[%d].visual" % i
			if cue_style == draft: return sub
			if session.resolve(cue_style.impact) == draft: return sub + ".impact"
	return ""

func resolve(session: Session, doc: Doc, location: String, active: Doc) -> void:
	file = doc.path
	path = location
	target = doc
	var route := location.trim_prefix("$.") if location != "$" else ""
	if doc.draft is SkillVisual or doc.draft is VisualPhase:
		var docs := session.documents()
		if active in docs: docs.push_front(active)
		for owner in docs:
			var prefix := _prefix(session,owner,doc.draft)
			if prefix:
				target = owner
				route = prefix + ("." + route if route else "")
				break
		if target == doc: fallback = "Relink this file or undo the unlink to inspect it."
	elif doc not in session.documents(): fallback = "Relink this file or undo the unlink to inspect it."
	outline = "AI" if target == session.rule else "Skill"
	if target.draft is StatusDefinition:
		outline = Session.status_key(target)
		labels.append("Status / " + target.draft.title)
		var section := Fields.StatusForms.section_for(route.get_slice(".",0).get_slice("[",0))
		if section in Fields.StatusForms.sections(target.draft) and route.get_slice(".",0) not in ["visual","empowered_visual"]:
			outline += "." + section
			labels.append(section)
	elif target == session.rule: labels.append("AI")
	var node: Resource = target.draft
	var parts := route.split(".",false)
	var in_form := false
	var locked := false
	for i in parts.size():
		var part := parts[i]
		var name := StringName(part.get_slice("[",0))
		var pos := part.get_slice("[",1).to_int() if "[" in part else -1
		if not node or not name in node:
			fallback = "Review the resource in the Inspector."
			break
		var value: Variant = node.get(name)
		if pos >= 0:
			if not value is Array or pos >= value.size():
				fallback = "This entry moved. Refresh the review."
				break
			value = value[pos]
		var slot_label := ""
		for slot in Doc.Slots.for_owner(node):
			if slot.field == name: slot_label = slot.label
		var label := slot_label if slot_label else Fields.field_label(node,name)
		if pos >= 0:
			if slot_label and value is Resource:
				var kind: String = value.get_script().resource_path.get_file().get_basename().trim_suffix("_effect").capitalize()
				if value is SkillVisual.Cue: kind = "Cue"
				label += " → %d %s" % [pos+1,kind]
			else: label += " %d" % (pos+1)
		labels.append(label)
		if value is ScalableParameter and i+1 < parts.size() and parts[i+1] != "base": labels.append("Scaling")
		if not locked:
			if node == target.draft and name in [&"visual",&"empowered_visual"]:
				field = name
			elif node is SkillVisual and name == &"cues":
				focus = Visuals.CUES
				index = pos
			elif node is SkillVisual.Cue:
				requested = part
				if name == &"visual" and i+1 < parts.size():
					if parts[i+1] == "impact" and value and not Session.Graph.external(value) and not shared:
						response = index
						index = -1
						requested = ""
					else:
						fallback = "Inspect the response profile from this cue's Visual link."
						locked = true
			elif node is SkillVisual and name in Visuals.SLOTS:
				focus = Visuals.SLOTS.find(name)
			elif node is VisualPhase and name == &"components":
				index = pos
			elif slot_label and not in_form:
				outline += "." + part
				if pos < 0 and value is Resource: outline += ".value"
			else:
				if not in_form: requested = str(node.get_instance_id())
				in_form = true
				requested = "targeting" if node is SkillDefinition and name == &"targeting" and value else requested + "." + part
		if value is Resource:
			node = value
			# An issue on the status picker belongs to its consumer. The
			# external file is only the destination for paths inside it.
			if node is StatusDefinition and i+1 == parts.size(): continue
			if Session.Graph.external(node):
				file = node.resource_path
				if node is SkillVisual or node is VisualPhase: node = session.resolve(node)
				if node == doc.draft: shared = ""
				elif not session.visuals.has(file): shared = file
		else: node = null
	if labels.is_empty(): labels.append(outline)
	if shared: fallback += " Shared file. Open it in the Inspector or explicitly edit a local copy."
