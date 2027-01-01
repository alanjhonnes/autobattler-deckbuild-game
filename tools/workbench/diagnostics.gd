@tool
extends RefCounted

const Graph = preload("graph.gd")
const Slots = preload("slots.gd")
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
	_structure(root, "$", {}, {}, issues)
	if issues: return issues
	if root is SkillDefinition or root is StatusDefinition:
		if root.id.is_empty(): _problem(issues, "identity", "$.id", "Choose an ID")
		if root.title.is_empty(): _problem(issues, "identity", "$.title", "Choose a title")
	if root is SkillDefinition:
		_sequence(root.effects, "$.effects", false, false, issues)
	elif root is StatusDefinition:
		for i in root.reactions.size():
			_reaction(root.reactions[i], "$.reactions[%d]" % i, issues)
	elif root is TriggeredReaction:
		_reaction(root, "$", issues)
	elif root is SkillRule:
		if not root.skill: _problem(issues, "missing", "$.skill", "Choose a skill")
		for i in root.conditions.size():
			_errors(root.conditions[i].validate(), "$.conditions[%d]" % i, issues)
		for i in root.rankings.size():
			var rank: TargetRanking = root.rankings[i]
			var valid := rank.kind in TargetRanking.Kind.values()
			if rank.kind == TargetRanking.Kind.MISSING_STATUS: valid = rank.status != null
			if rank.kind in [TargetRanking.Kind.HIGHEST_QUERY, TargetRanking.Kind.LOWEST_QUERY]:
				valid = rank.query != null and rank.query.valid() and rank.measure in StatusQuery.Measure.values()
			if not valid: _problem(issues, "ranking", "$.rankings[%d]" % i, "Invalid target ranking")
		return issues
	elif root is SkillVisual:
		_visual(root, "$", issues)
	elif root is VisualPhase:
		_phase(root, "$", issues)
		return issues
	elif root is VisualComponent:
		if not root.valid(): _problem(issues, "component", "$", "Invalid visual component")
		return issues
	else:
		_problem(issues, "unsupported", "$", "Unsupported document type")
		return issues
	if root is SkillDefinition or root is StatusDefinition:
		if root.visual: _visual(root.visual, "$.visual", issues)
		if root is EmpowermentDefinition and root.empowered_visual: _visual(root.empowered_visual, "$.empowered_visual", issues)
	if issues.is_empty(): _errors(root.validate(), "$", issues)
	return issues

static func _visual(style: SkillVisual, path: String, issues: Array) -> void:
	for field in [&"casting", &"projectile", &"impact", &"persistent"]:
		if style.get(field): _phase(style.get(field),path+"."+field,issues)
	var seen := {}
	for i in style.cues.size():
		var cue := style.cues[i]
		var at := path + ".cues[%d]" % i
		if seen.has(cue): _problem(issues,"duplicate",at,"Copy the cue before repeating it")
		seen[cue] = true
		if not cue.visual and not cue.audio_family: _problem(issues,"cue",at,"Choose a visual or audio family")
		if not is_finite(cue.delay) or cue.delay < 0: _problem(issues,"cue",at+".delay","Use a nonnegative visual delay")
		if cue.visual and cue.visual.impact: _phase(cue.visual.impact,at+".visual.impact",issues)
		if not cue.valid() and issues.is_empty(): _problem(issues,"cue",at,"Invalid event, condition, role, scope, audio or visual")

static func _phase(phase: VisualPhase, path: String, issues: Array) -> void:
	var keys := {}
	for i in phase.components.size():
		var part := phase.components[i]
		var at := path + ".components[%d]" % i
		if not part.valid(): _problem(issues, "component", at, "Invalid visual component")
		if part.key and keys.has(part.key): _problem(issues, "duplicate", at + ".key", "Duplicate component key")
		keys[part.key] = true
		if (part is TrailEffect or part is ProjectileBodyEffect) and not phase is ProjectileProfile:
			_problem(issues, "flight", at, "This component requires a projectile")
	if not phase.valid(): _problem(issues, "phase", path, "Invalid or empty phase")
	if phase is ProjectileProfile and phase.trajectory != ProjectileProfile.Path.BEAM and phase.seconds <= 0:
		_problem(issues, "flight", path + ".seconds", "Set a positive flight time")

static func _reaction(rule: TriggeredReaction, path: String, issues: Array) -> void:
	var hit := rule.trigger in HIT_HOOKS
	for i in rule.conditions.size():
		if rule.conditions[i] in [Filter.LANDED, Filter.DAMAGED] and not hit:
			_problem(issues, "hit_required", path + ".conditions[%d]" % i, "Select a hook that supplies a hit result")
	_sequence(rule.effects, path + ".effects", hit, true, issues)

static func _sequence(effects: Array, path: String, hit: bool, reaction: bool, issues: Array) -> void:
	for i in effects.size():
		var effect: SkillEffect = effects[i]
		var at := path + "[%d]" % i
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
				_sequence(value if slot.many else [value], branch, hit or slot.context == Slots.Context.HIT, reaction, issues)

static func has_cycle(root: Resource) -> bool:
	var issues: Array[Dictionary] = []
	_structure(root, "$", {}, {}, issues)
	return issues.any(func(issue): return issue.code == "cycle")

## Guard accessors and recursive gameplay validators against incomplete drafts.
static func _structure(node: Resource, path: String, active: Dictionary, seen: Dictionary, issues: Array) -> void:
	if active.has(node):
		_problem(issues, "cycle", path, "Circular reference to " + active[node])
		return
	if seen.has(node): return
	seen[node] = true
	active[node] = path
	for field in Graph.fields(node):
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
				_problem(issues, "missing", at, "Missing required resource")
	active.erase(node)

static func _errors(errors: PackedStringArray, path: String, issues: Array) -> void:
	for error in errors: _problem(issues, "validation", path, error)

static func _problem(issues: Array, code: String, path: String, message: String) -> void:
	issues.append({"code": code, "path": path, "message": message})
