@tool
extends RefCounted

const Document = preload("res://tools/workbench/document.gd")
const Store = preload("res://tools/workbench/store.gd")
const Graph = preload("res://tools/workbench/graph.gd")
const Types = preload("res://combat/definitions/skill_type_registry.gd")
const Stance = preload("res://combat/effects/stance_effect.gd")
const OpenSlot = preload("res://combat/ai/open_weapon_slot.gd")
const Timing = SkillDefinition.Timing
const Category = StatusDefinition.Category
const Pattern = TargetSelector.Pattern
const CATALOG := "res://content/catalog.tres"

const Links = preload("res://tools/workbench/status_links.gd")
var primary_status: Document
var skill: Document
var rule: Document
var statuses: Array[Document] = []
var visuals := {} # File path → explicitly opened visual or phase document.
var folder := "res://content/"

func primary() -> Document:
	return primary_status if primary_status else skill

func root_selection() -> String:
	return status_key(primary_status) if primary_status else "Skill"

# Selection and history belong to a document, even if two gameplay IDs match.
static func status_key(doc: Document) -> String:
	return "Status #" + str(doc.get_instance_id())

func create_status(id: String, caption: String, source: StatusDefinition = null) -> void:
	primary_status = Document.new(source if source else StatusDefinition.new(),folder+"statuses/"+id+".tres")
	primary_status.draft.id = id
	primary_status.draft.title = caption
	statuses.append(primary_status)

func open_file(path: String, catalog: ContentCatalog) -> void:
	var opened: Document = Document.open(path)
	if not opened: return
	if opened.draft is StatusDefinition:
		primary_status = opened
		statuses.append(opened)
		return
	if not opened.draft is SkillDefinition: return
	skill = opened
	for preset in catalog.collectibles + catalog.reserve:
		if preset.skill.resource_path == path and Graph.external(preset):
			rule = Document.open(preset.resource_path)
			return
	var candidate := folder + "ai/" + path.get_file()
	if FileAccess.file_exists(candidate):
		var data := ResourceLoader.load(candidate, "", ResourceLoader.CACHE_MODE_IGNORE) as SkillRule
		if data and data.skill and data.skill.resource_path == path: rule = Document.new(data)

func documents(include_detached := false) -> Array[Document]:
	var docs: Array[Document] = [primary()]
	if rule: docs.append(rule)
	if include_detached:
		for doc: Document in statuses + visuals.values():
			if doc not in docs and doc.has_pending_edits(): docs.append(doc)
	if not statuses.is_empty(): _collect_statuses(docs)
	if visuals:
		for doc in docs.duplicate():
			if doc != skill and not doc.draft is StatusDefinition: continue
			_collect_visual(doc.draft.visual, docs)
			if doc.draft is EmpowermentDefinition: _collect_visual(doc.draft.empowered_visual, docs)
	return docs

func detached_edits() -> Array[Document]:
	var linked := documents()
	var result: Array[Document] = []
	for doc in documents(true):
		if doc not in linked and doc.dirty(): result.append(doc)
	return result

func resolve(source: Resource) -> Resource:
	if not source or not Graph.external(source): return source
	if visuals.has(source.resource_path): return visuals[source.resource_path].draft
	for doc in statuses:
		if doc.path == source.resource_path: return doc.draft
	return source

func _collect_visual(style: SkillVisual, docs: Array[Document], seen := {}) -> void:
	if not style: return
	var linked: Document = visuals.get(style.resource_path)
	if linked:
		style = linked.draft
		if linked not in docs: docs.append(linked)
	if seen.has(style): return
	seen[style] = true
	for cue in style.cues:
		if cue: _collect_visual(cue.visual,docs,seen)
	for phase in [style.casting, style.projectile, style.impact, style.persistent]:
		if not phase: continue
		var file: Document = visuals.get(phase.resource_path)
		if file and file not in docs: docs.append(file)

func open_visual(source: Resource) -> Document:
	if not (source is SkillVisual or source is VisualPhase) or not Graph.external(source): return null
	var path := source.resource_path
	if not visuals.has(path):
		var file: Document = Document.open(path)
		if not file or file.draft.get_script() != source.get_script(): return null
		visuals[path] = file
	return visuals[path]

func _collect_statuses(docs: Array[Document]) -> void:
	var linked := {}
	for doc in statuses: linked[doc.path] = doc
	var cursor := 0
	while cursor < docs.size():
		var root := docs[cursor].draft
		cursor += 1
		if root is VisualPhase or root is SkillVisual: continue
		for ref in Links.scan(root).values():
			if not ref is StatusDefinition: continue
			var doc: Document = linked.get(ref.resource_path)
			if doc and doc not in docs: docs.append(doc)

func status_choices(saved: Array) -> Array:
	var choices := []
	var paths := {}
	for doc in statuses:
		choices.append(doc.draft)
		paths[doc.path] = true
	for status in saved:
		if not paths.has(status.resource_path): choices.append(status)
	return choices

func preview_skill() -> SkillDefinition:
	if not skill: return null
	return Store.project(skill.draft, documents()) as SkillDefinition

func snapshot(path: String) -> String:
	if not skill: return "Open an applying skill to run the VFX Lab."
	var docs := documents()
	var view := Store.DraftGraph.new(docs)
	if view.inspect(docs): return "Resolve the listed problems before opening the Lab."
	var copy := view.project(skill.draft) as SkillDefinition
	if not copy: return "The combined draft is invalid."
	# The Lab resolves caster equipment and profession by identity.
	copy.profession = skill.draft.profession
	copy.weapon = skill.draft.weapon
	var result := ResourceSaver.save(copy,path)
	if result != OK: return "Could not create a Lab snapshot: " + error_string(result)
	return ""

func dirty() -> bool:
	for doc in documents(true):
		if doc.dirty(): return true
	return false

func review_registration() -> Store.Registration:
	return Store.Registration.new(CATALOG,documents())

func save(include_detached := false, registration: Store.Registration = null) -> PackedStringArray:
	return Store.save(documents(include_detached), CATALOG, registration)

static func valid_id(id: String) -> bool:
	return id.is_valid_ascii_identifier() and id == id.to_lower() and not id.begins_with("_")

func create(id: String, title: String, mask: int, original = null) -> void:
	var source: SkillDefinition = original.skill.draft if original else SkillDefinition.new()
	skill = Document.new(source, folder + "skills/" + id + ".tres")
	var draft: SkillDefinition = skill.draft
	draft.id = id
	draft.title = title
	if not original:
		draft.type_flags = mask
		_start(draft)
	var ai := SkillRule.new()
	if original and original.rule: ai = original.rule.draft
	rule = Document.new(ai, folder + "ai/" + id + ".tres")
	rule.draft.skill = draft
	if not original and mask & (Types.bit(&"imbuement") | Types.bit(&"enhancement")):
		var condition := OpenSlot.new()
		condition.slot = &"imbuement" if mask & Types.bit(&"imbuement") else &"enhancement"
		rule.draft.conditions.append(condition)
		rule.draft.rankings[0].kind = TargetRanking.Kind.FASTEST_WEAPON

func add_rule() -> void:
	var data := SkillRule.new()
	data.skill = skill.draft
	rule = Document.new(data, folder + "ai/" + String(skill.draft.id) + ".tres")

static func starter_empowerment() -> EmpowermentDefinition:
	var status := EmpowermentDefinition.new()
	var bonus := EmpowermentModifier.new()
	bonus.value = 0.2
	status.bonuses.append(bonus)
	status.required_tags.append(&"spell")
	return status

func _start(draft: SkillDefinition) -> void:
	var types := Types.resolve(draft.type_flags)
	draft.cooldown = 10
	draft.timing = Timing.CAST if &"spell" in types or &"enhancement" in types else Timing.INSTANT
	if &"spell" in types: draft.energy_cost = 5
	if &"flash_enchantment" in types: draft.timing = Timing.INSTANT
	if &"attack" in types:
		draft.timing = Timing.WEAPON
		draft.effects.append(weapon_hit())
	elif &"sigil" in types or &"stance" in types or &"curse" in types or &"buff" in types or &"enhancement" in types or &"enchantment" in types:
		var application: ApplyStatusEffect = ApplyStatusEffect.new()
		var status := StatusDefinition.new()
		status.category = Category.BUFF
		if &"sigil" in types:
			application = GrantEmpowermentEffect.new()
			status = starter_empowerment()
		else:
			if &"stance" in types:
				application = Stance.new()
				status.category = Category.STANCE
			if &"curse" in types: status.category = Category.CURSE
			var modifier := StatusDefinition.Modifier.new()
			modifier.stat = CombatStat.Type.ARMOR
			modifier.value = -5 if status.category == Category.CURSE else 5
			status.stat_modifiers.append(modifier)
		status.stacking = StatusDefinition.Stacking.REFRESH
		status.duration = 10.0
		draft.targets_ally = status.category != Category.CURSE
		if &"stance" in types or &"sigil" in types or &"flash_enchantment" in types: draft.targeting.pattern = Pattern.SELF
		var doc := status_draft(status, String(draft.id))
		application.status = doc.draft
		draft.effects.append(application)
	elif &"shout" in types:
		draft.targets_ally = true
		draft.targeting.pattern = Pattern.ALL
		draft.effects.append(HealEffect.new())
	else:
		draft.effects.append(DamageEffect.new())

func status_draft(source: StatusDefinition, id: String) -> Document:
	var doc := Document.new(resolve(source), folder + "statuses/" + id + ".tres")
	doc.draft.id = id
	doc.draft.title = primary().draft.title
	statuses.append(doc)
	return doc

static func weapon_hit() -> HitEffect:
	var hit := HitEffect.new()
	var damage := DamageEffect.new()
	damage.weapon_percent = 100
	hit.hit = damage
	return hit

## A conversion only proposes compatible header edits. Never rebuild a payload,
## discard a formula or overwrite a dormant timing parameter.
func conversion(mask: int) -> Dictionary:
	var draft: SkillDefinition = skill.draft
	var types := Types.resolve(mask)
	var changes := [[draft, &"type_flags", mask]]
	var notes := PackedStringArray(["Types   " + (Types.labels(mask) if mask else "Untyped")])
	var cast := (&"spell" in types and &"flash_enchantment" not in types) or &"enhancement" in types
	var self_only := &"flash_enchantment" in types or &"stance" in types
	var instant := self_only or &"shout" in types
	var conflict := (cast and instant) or (&"spell" in types and (&"signet" in types or &"buff" in types)) or (self_only and &"curse" in types)
	if conflict: notes.append("Conflicting type requirements. Remove a type to continue.")
	if not conflict:
		if (instant and draft.timing != Timing.INSTANT) or (cast and draft.timing != Timing.CAST):
			changes.append([draft, &"timing", Timing.INSTANT if instant else Timing.CAST])
			notes.append("Timing   " + ("Instant" if instant else "Cast"))
		if self_only and draft.targeting and (not draft.targets_ally or draft.targeting.pattern != Pattern.SELF):
			changes.append([draft, &"targets_ally", true])
			changes.append([draft.targeting, &"pattern", Pattern.SELF])
			notes.append("Recipient   Self")
		if &"curse" in types and draft.targets_ally:
			changes.append([draft, &"targets_ally", false])
			if draft.targeting and draft.targeting.pattern == Pattern.SELF:
				changes.append([draft.targeting, &"pattern", Pattern.SINGLE])
			notes.append("Recipient   Enemy")
		if &"spell" in types and draft.energy_cost_parameter and draft.energy_cost == 0 and not draft.energy_cost_parameter.formula:
			changes.append([draft.energy_cost_parameter, &"base", 5.0])
			notes.append("Base energy   5")
		if &"signet" in types: notes.append("Signets must be free. Review cost fields and formulas.")
	notes.append("Existing effects and scaling stay in place.")
	return {"changes":changes, "text":"\n".join(notes), "conflict":conflict}

static func hint(kind: StringName) -> String:
	match kind:
		&"attack": return "Choose weapon speed or a timed cast. Put consequences under the hit."
		&"spell": return "Spend energy and cast, except for Flash Enchantments."
		&"stance": return "Instant self stance. Replaces the active stance."
		&"shout": return "Instant activation. Choose who receives the shout."
		&"signet": return "No energy, adrenaline or cost formulas."
		&"sigil": return "Grant an empowerment for a spell. Configure eligible actions and uses."
		&"enhancement": return "Cast a timed benefit. Review the weapon slot."
		&"imbuement": return "Cast a weapon benefit. Add reactions on the linked status."
		&"curse": return "Apply a timed curse to enemies."
		&"enchantment": return "Cast a timed beneficial status."
		&"flash_enchantment": return "Instant self enchantment with an energy cost."
		&"seal": return "A spell with an editable payload."
		&"buff": return "Apply a timed nonmagical benefit."
	return "Choose any timing, recipient and effect."
