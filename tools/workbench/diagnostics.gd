@tool
extends RefCounted

const EnemyVariant = preload("res://combat/definitions/enemy_variant.gd")
const Graph = preload("graph.gd")
const Slots = preload("slots.gd")
const Locations = preload("validation_locations.gd")
const Hook = CombatReaction.Hook
const Filter = TriggeredReaction.Condition
const HIT_HOOKS := [Hook.HIT_ATTEMPT, Hook.HIT_RESOLVED, Hook.AFTER_HIT, Hook.BLOCK]

## Keep occurrence paths in diagnostics. The same object may be legal in one
## branch and unusable in another. Only structural checks deduplicate by identity.
static func inspect_root(root: Resource) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	if not root:
		_problem(issues, "missing", "$", "Choose a resource")
		return issues
	# The skill has its own document. Following the AI rule's backlink here
	# duplicates skill errors and short-circuits validation of the rule itself.
	# Keep has_cycle() below independent so edits still check the full graph.
	_structure(root, "$", {}, {}, issues, root is SkillRule)
	if issues: return issues
	if root is SkillDefinition or root is StatusDefinition:
		if root.id.is_empty(): _problem(issues, "identity", "$.id", "Choose an ID")
		if root.title.is_empty(): _problem(issues, "identity", "$.title", "Choose a title")
	if root is SkillDefinition:
		_sequence(root.effects, "$.effects", false, false, issues)
	elif root is StatusDefinition:
		preload("status_links.gd").validate(root,issues)
		for i in root.reactions.size():
			_reaction(root.reactions[i], "$.reactions[%d]" % i, issues)
	elif root is TriggeredReaction:
		_reaction(root, "$", issues)
	elif root is CombatantDefinition or root is EnemyVariant:
		var unit: CombatantDefinition = root if root is CombatantDefinition else root.resolve()
		if not unit or unit.primary:
			_problem(issues,"parent","$","Choose a non-playable enemy base.")
			return issues
		if not unit.id or unit.title.strip_edges().is_empty(): _problem(issues,"identity","$.title","Provide an ID and name.")
		for field in ["weapon","appearance","basic_attack"]:
			if not unit.get(field): _problem(issues,"missing","$."+field,"Choose "+field.capitalize())
		if unit.weapon and (unit.attack <= 0 or unit.weapon.attack_time <= 0 or not is_finite(unit.weapon.attack_time)):
			_problem(issues,"weapon","$.weapon","Use positive damage and attack time.")
		for field in EnemyVariant.STATS:
			var value := float(unit.get(field))
			if not is_finite(value) or value < 0 or (value == 0 and field in ["max_health","attack_speed","cast_speed"]):
				_problem(issues,"range","$."+field,"Invalid "+field.capitalize())
		for i in unit.priorities.size():
			for issue in inspect_root(unit.priorities[i]):
				_problem(issues,"rule","$.priorities[%d]" % i,"Priority %d: %s" % [i+1,issue.message])
		return issues
	elif root is SkillRule:
		if not root.skill: _problem(issues, "missing", "$.skill", "Choose a skill")
		for i in root.conditions.size():
			Locations.report(root.conditions[i], "$.conditions[%d]" % i, root.conditions[i].validate(), issues)
		for i in root.rankings.size():
			var rank: TargetRanking = root.rankings[i]
			var valid := rank.kind in TargetRanking.Kind.values()
			if rank.kind == TargetRanking.Kind.MISSING_STATUS: valid = rank.status != null
			if rank.kind in [TargetRanking.Kind.HIGHEST_QUERY, TargetRanking.Kind.LOWEST_QUERY]:
				valid = rank.query != null and rank.query.valid() and rank.measure in StatusQuery.Measure.values()
			if not valid:
				var fields := ["kind"]
				if rank.kind == TargetRanking.Kind.MISSING_STATUS: fields = ["status"]
				if rank.kind in [TargetRanking.Kind.HIGHEST_QUERY, TargetRanking.Kind.LOWEST_QUERY]:
					fields.clear()
					if not rank.query: fields.append("query")
					elif not rank.query.valid(): fields.append_array(Locations.query_fields(rank.query,"query"))
					if rank.measure not in StatusQuery.Measure.values(): fields.append("measure")
				Locations.fields_issue(issues,"ranking","$.rankings[%d]" % i,"Choose a valid ranking and its required inputs.",fields)
		return issues
	elif root is SkillVisual:
		_visual(root, "$", issues)
	elif root is VisualPhase:
		_phase(root, "$", issues)
		return issues
	elif root is VisualComponent:
		_component(root, "$", issues)
		return issues
	else:
		_problem(issues, "unsupported", "$", "Unsupported document type")
		return issues
	if root is SkillDefinition or root is StatusDefinition:
		if root.visual: _visual(root.visual, "$.visual", issues)
		if root is EmpowermentDefinition and root.empowered_visual: _visual(root.empowered_visual, "$.empowered_visual", issues)
	if issues.is_empty(): Locations.report(root, "$", root.validate(), issues)
	return issues

static func _visual(style: SkillVisual, path: String, issues: Array) -> void:
	for field in [&"casting", &"projectile", &"impact", &"persistent"]:
		if style.get(field): _phase(style.get(field),path+"."+field,issues)
	_style_fields(style,path,issues)
	var seen := {}
	for i in style.cues.size():
		var cue := style.cues[i]
		var at := path + ".cues[%d]" % i
		if seen.has(cue): _problem(issues,"duplicate",at,"Copy the cue before repeating it", [seen[cue]])
		else: seen[cue] = at
		if not cue.visual and not cue.audio_family:
			issues.append({"code":"cue","path":at,"paths":[at+".visual",at+".audio_family"],"message":"Choose a visual or audio family."})
		if not is_finite(cue.delay) or cue.delay < 0: _problem(issues,"cue",at+".delay","Use a nonnegative visual delay")
		var options := {"event":SkillVisual.Cue.EVENTS, "scope":SkillVisual.Cue.Scope.values(), "anchor":SkillVisual.Cue.Anchor.values(), "source":SkillVisual.Cue.Anchor.values(), "audio_family":SkillVisual.AUDIO}
		for field in options:
			if cue.get(field) not in options[field]: _problem(issues,"cue",at+"."+field,"Choose a listed cue option.")
		for j in cue.conditions.size():
			if cue.conditions[j] not in SkillVisual.Cue.Condition.values():
				_problem(issues,"cue",at+".conditions[%d]" % j,"Remove the unknown condition.")
		if cue.visual:
			var before := issues.size()
			_style_fields(cue.visual,at+".visual",issues)
			for slot in [&"casting",&"projectile",&"impact",&"persistent"]:
				var phase: VisualPhase = cue.visual.get(slot)
				if phase and (slot == &"impact" or not phase.valid()): _phase(phase,at+".visual."+slot,issues)
			if issues.size() == before and not cue.visual.valid_style(): _problem(issues,"cue",at+".visual","Repair or replace the response profile.")

static func _style_fields(style: SkillVisual, path: String, issues: Array) -> void:
	if style.valid_style(): return
	if not Vector4(style.tint.r,style.tint.g,style.tint.b,style.tint.a).is_finite(): _problem(issues,"profile",path+".tint","Choose a finite color.")
	if not is_finite(style.power) or style.power < 0: _problem(issues,"profile",path+".power","Use nonnegative power.")
	if style.audio_family not in SkillVisual.AUDIO: _problem(issues,"profile",path+".audio_family","Choose a listed audio family.")
	if style.icon not in SkillVisual.ICONS and not preload("res://combat/view/vfx/insignia.gd").PATHS.has(style.icon):
		_problem(issues,"profile",path+".icon","Choose a listed icon.")
	for field in ["casting","impact","persistent"]:
		if style.get(field) is ProjectileProfile: _problem(issues,"profile",path+"."+field,"Replace the projectile with a non-flight phase.")

static func _component(part: VisualComponent, path: String, issues: Array) -> void:
	if part.valid(): return
	# Exercise the component's own validator on isolated defaults, never on a mutated draft.
	var probe: VisualComponent = part.get_script().new()
	var fields := []
	if probe.valid():
		for field in Graph.fields(part):
			var original: Variant = probe.get(field)
			if original == part.get(field): continue
			probe.set(field,part.get(field))
			if not probe.valid(): fields.append(String(field))
			probe.set(field,original)
	if "expansion" in part and part.radius + part.expansion < 0:
		for name in ["radius","expansion"]:
			if name not in fields: fields.append(name)
	Locations.fields_issue(issues,"component",path,"Invalid visual component. Adjust the highlighted values or replace the component.",fields)

static func _phase(phase: VisualPhase, path: String, issues: Array) -> void:
	var before := issues.size()
	var keys := {}
	for i in phase.components.size():
		var part := phase.components[i]
		var at := path + ".components[%d]" % i
		_component(part, at, issues)
		if part.key and keys.has(part.key): _problem(issues, "duplicate", at + ".key", "Duplicate component key. Rename one key.", [keys[part.key]])
		else: keys[part.key] = at + ".key"
		if (part is TrailEffect or part is ProjectileBodyEffect) and not phase is ProjectileProfile:
			_problem(issues, "flight", at, "This component requires a projectile")
	if not phase.components: _problem(issues,"phase",path+".components","Add a component or unlink the empty phase.")
	if not is_finite(phase.seconds) or phase.seconds < 0: _problem(issues,"phase",path+".seconds","Set a nonnegative duration.")
	if not phase.overlap_offset.is_finite(): _problem(issues,"phase",path+".overlap_offset","Set a finite offset.")
	if phase.priority not in VisualComponent.Priority.values(): _problem(issues,"phase",path+".priority","Choose a listed priority.")
	if phase is ProjectileProfile:
		if phase.trajectory not in ProjectileProfile.Path.values(): _problem(issues,"flight",path+".trajectory","Choose a trajectory.")
		if phase.trajectory == ProjectileProfile.Path.CURVE and not phase.elevation: _problem(issues,"flight",path+".elevation","Choose an elevation curve or change trajectory.",[path+".trajectory"])
		if phase.samples < 2 or phase.samples > 64: _problem(issues,"flight",path+".samples","Use 2 to 64 samples.")
		for key in ["flight_fraction","sample_step"]:
			if not (phase.get(key) > 0 and phase.get(key) <= 1): _problem(issues,"flight",path+"."+key,"Use a value above zero and at most one.")
		for key in ["height","far_height"]:
			if not is_finite(phase.get(key)): _problem(issues,"flight",path+"."+key,"Use a finite height.")
	if issues.size() == before and not phase.valid(): _problem(issues, "phase", path, "Review the invalid phase settings.")
	if phase is ProjectileProfile and phase.trajectory != ProjectileProfile.Path.BEAM and phase.seconds <= 0:
		_problem(issues, "flight", path + ".seconds", "Set a positive flight time")

static func _reaction(rule: TriggeredReaction, path: String, issues: Array) -> void:
	var hit := rule.trigger in HIT_HOOKS
	for i in rule.conditions.size():
		if rule.conditions[i] in [Filter.LANDED, Filter.DAMAGED] and not hit:
			_problem(issues, "hit_required", path + ".conditions[%d]" % i, "Select a hook that supplies a hit result", [path + ".trigger"])
	_sequence(rule.effects, path + ".effects", hit, true, issues)

static func _sequence(effects: Array, path: String, hit: bool, reaction: bool, issues: Array, many := true) -> void:
	for i in effects.size():
		var effect: SkillEffect = effects[i]
		var at := path + ("[%d]" % i if many else "")
		if effect is HealEffect:
			if effect.basis == HealEffect.HealBasis.HIT_DAMAGE_PERCENT and not hit:
				_problem(issues, "hit_required", at + ".basis", "Move this heal to a hit branch")
			if effect.basis == HealEffect.HealBasis.ENERGY_PERCENT_FROM_STATUS and not reaction:
				_problem(issues, "status_required", at + ".basis", "Requires a triggering status")
		if effect is ConsumeStatusEffect and effect.triggering_only and not reaction:
			_problem(issues, "status_required", at + ".triggering_only", "Use a query outside a status reaction")
		if effect is ConditionalEffect and effect.check in [ConditionalEffect.Check.PRIOR_ABSENT, ConditionalEffect.Check.PRIOR_STACKS] and not hit:
			_problem(issues, "hit_required", at + ".check", "Prior stacks require a hit snapshot")
		for slot: Slots in Slots.for_owner(effect):
			var value: Variant = effect.get(slot.field)
			if value == null: continue
			var branch := at + "." + String(slot.field)
			if not slot.many and not slot.accepts(effect, value):
				_problem(issues, "slot", branch, "Invalid " + slot.label.to_lower())
			elif slot.context != Slots.Context.PRODUCER:
				_sequence(value if slot.many else [value], branch, hit or slot.context == Slots.Context.HIT, reaction, issues, slot.many)

static func has_cycle(root: Resource) -> bool:
	var issues: Array[Dictionary] = []
	_structure(root, "$", {}, {}, issues)
	return issues.any(func(issue): return issue.code == "cycle")

## Guard accessors and recursive gameplay validators against incomplete drafts.
static func _structure(node: Resource, path: String, active: Dictionary, seen: Dictionary, issues: Array, skip_skill_link := false) -> void:
	if active.has(node):
		_problem(issues, "cycle", path, "Circular reference to " + active[node])
		return
	if seen.has(node): return
	seen[node] = true
	active[node] = path
	for field in Graph.fields(node):
		if skip_skill_link and field == &"skill": continue
		var at := path + "." + String(field)
		var value: Variant = node.get(field)
		if value is Resource:
			_structure(value, at, active, seen, issues)
		elif value is Array:
			for i in value.size():
				var slot := at + "[%d]" % i
				if value[i] == null: _problem(issues, "missing", slot, "Fill or remove this entry")
				elif value[i] is Resource: _structure(value[i], slot, active, seen, issues)
		elif value == null:
			if ((node is SkillDefinition or node is SkillEffect) and String(field).ends_with("_parameter")) \
					or (node is HitEffect and field == &"hit") or (node is MultiHitEffect and field == &"strike") \
					or (node is ApplyStatusEffect and field == &"status") or (node is FormulaTerm and field == &"value"):
				_problem(issues, "missing", at, "Choose a Value for this term or remove it." if node is FormulaTerm else "Missing required resource. Create or select it.")
	active.erase(node)

static func _problem(issues: Array, code: String, path: String, message: String, related := []) -> void:
	issues.append({"code": code, "path": path, "paths": related + [path] if code == "duplicate" else [path] + related, "message": message})
