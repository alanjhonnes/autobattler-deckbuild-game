@tool
extends RefCounted

const Document = preload("res://tools/workbench/document.gd")
const Store = preload("res://tools/workbench/store.gd")
const Diagnostics = preload("res://tools/workbench/diagnostics.gd")
const Catalog = preload("res://content/catalog.tres")
const Venom = preload("res://content/skills/venom_strike.tres")
const Fire = preload("res://content/visuals/fireball.tres")

func run(t) -> bool:
	for item in Catalog.skills:
		_clean(t, item)
		_clean(t, item.visual)
	for status in Catalog.statuses: _clean(t, status)
	for rule in Catalog.collectibles: _clean(t, rule)
	_slots(t)
	_history(t)
	_invalid(t)
	_files(t)
	return true

func _clean(t, item: Resource) -> void:
	var issues := Diagnostics.inspect_root(item)
	t.check(issues.is_empty(), item.resource_path + " " + str(issues))

func _slots(t) -> void:
	var doc := Document.new(SkillDefinition.new())
	var hit := HitEffect.new()
	t.check(doc.insert(doc.draft, &"effects", hit), "Add hit group")
	t.check(not doc.insert(hit, &"hit", HealEffect.new()), "Reject nonproducer")
	t.check(doc.insert(hit, &"hit", DamageEffect.new()), "Accept hit producer")
	t.check(doc.insert(hit, &"on_hit", HealEffect.new()), "Add consequence")
	var visual := Document.new(SkillVisual.new())
	var phase := VisualPhase.new()
	t.check(visual.insert(visual.draft, &"impact", phase), "Add impact phase")
	t.check(not visual.insert(phase, &"components", TrailEffect.new()), "Reject misplaced trail")
	t.check(visual.insert(phase, &"components", RingEffect.new()), "Add impact component")
	t.check(not visual.insert(visual.draft, &"casting", ProjectileProfile.new()), "Reject projectile in cast slot")

func _history(t) -> void:
	var doc := Document.new(Venom)
	var events := []
	doc.changed.connect(func(n): events.append(n))
	var group: HitEffect = doc.draft.effects[0]
	var poison: ApplyStatusEffect = group.on_hit[0]
	t.check(not doc.dirty() and group != Venom.effects[0], "Local branch cloned")
	t.check(not doc.insert(doc.draft, &"effects", Venom.effects[0]), "Reject cached subresource paste")
	t.check(doc.insert(doc.draft, &"effects", Venom.effects[0].duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)), "Accept detached paste")
	doc.undo()
	events.clear()
	t.check(poison.status == Venom.effects[0].on_hit[0].status, "Poison still linked")
	t.check(not doc.edit(poison.status, &"duration", 1.0), "Cannot edit external status")
	var count := poison.stack_count_parameter
	doc.selection = "header"
	t.check(doc.apply_changes("Tune", [[count, &"base", 2.0], [doc.draft, &"title", "Test"]], "hit"), "Grouped edit")
	t.check(doc.dirty() and poison.stack_count == 2 and Venom.effects[0].on_hit[0].stack_count == 1, "Source isolated")
	t.check(doc.undo() and not doc.dirty() and doc.selection == "header" and poison.stack_count == 1, "Undo command")
	t.check(doc.redo() and doc.selection == "hit" and events == [3,4,5], "One revision per operation")
	var list: Array[SkillEffect] = [group, group]
	t.check(doc.edit(doc.draft, &"effects", list), "Add repeated reference")
	list.clear()
	t.check(doc.draft.effects.size() == 2, "Input array detached")
	t.check(doc.make_unique(doc.draft, &"effects", 1) and doc.draft.effects[1] != group, "Unlink")
	t.check(doc.undo() and doc.draft.effects[1] == group, "Undo restores sharing")
	t.check(doc.edit(count, &"base", 3.0) and not doc.redo(), "Branch clears redo")
	var cycle: Array[SkillEffect] = [group]
	t.check(not doc.edit(group, &"on_hit", cycle) and group.on_hit[0] == poison, "Cycle rejected atomically")
	var visual := Document.new(Fire)
	t.check(not visual.edit(Fire.impact, &"seconds", 2.0), "Shared phase locked")
	t.check(visual.make_unique(visual.draft, &"impact"), "Explicit local copy")
	t.check(visual.edit(visual.draft.impact, &"seconds", 2.0) and Fire.impact.seconds != 2.0, "Edit local phase")
	var preview: SkillVisual = visual.preview()
	t.check(preview.projectile != Fire.projectile, "Preview has isolated external references")
	var status := Document.new(load("res://content/statuses/apply_poison.tres"))
	t.check(status.draft.description_values[0] == status.draft.reactions[0].effects[0].duration_parameter, "Description preserves shared parameter")

func _invalid(t) -> void:
	var draft := Document.new(Venom)
	var hit: HitEffect = draft.draft.effects[0]
	var heal := HealEffect.new()
	heal.basis = HealEffect.HealBasis.HIT_DAMAGE_PERCENT
	hit.on_damage_self.append(heal)
	draft.draft.effects.append(heal)
	var issues := draft.problems()
	t.check(issues.size() == 1 and issues[0].path == "$.effects[1].basis", "Same heal legal only inside hit")
	var gate := ConditionalEffect.new()
	gate.status = hit.on_hit[0].status
	gate.effects.append(HealEffect.new())
	draft.draft.effects[1] = gate
	t.check(draft.problems()[0].code == "hit_required", "Prior stacks require hit")
	var spend := ConsumeStatusEffect.new()
	spend.triggering_only = true
	draft.draft.effects[1] = spend
	t.check(draft.problems()[0].code == "status_required", "Spender requires status")
	var reaction := TriggeredReaction.new()
	reaction.trigger = CombatReaction.Hook.ACTION_RESOLVED
	reaction.conditions.append(TriggeredReaction.Condition.LANDED)
	reaction.effects.append(heal)
	t.check(Diagnostics.inspect_root(reaction)[0].code == "hit_required", "Non-hit hook")
	draft.draft.effects.pop_back()
	hit.hit = null
	t.check(draft.problems()[0].path == "$.effects[0].hit", "Missing producer")
	draft.draft.energy_cost_parameter = null
	t.check(draft.problems().size() == 2, "Missing required parameter is safe")
	var phase := VisualPhase.new()
	phase.components.append(TrailEffect.new())
	t.check(Diagnostics.inspect_root(phase)[0].code == "flight", "Flight-only slot")
	var ring := RingEffect.new()
	ring.key = &"repeat"
	phase.components = [ring,ring]
	t.check(Diagnostics.inspect_root(phase)[0].code == "duplicate", "Duplicate component key")
	var skill := SkillDefinition.new()
	skill.id = &"review"
	skill.title = "Review"
	var branch := HitEffect.new()
	branch.hit = DamageEffect.new()
	branch.hit.key = &"repeat"
	branch.key = &"repeat"
	skill.effects = [branch]
	issues = Diagnostics.inspect_root(skill)
	t.check(issues[0].paths == ["$.effects[0].key","$.effects[0].hit.key"],"Both effect keys include the producer without a synthetic index")
	branch.hit.key = &""
	var condition := CombatCondition.new()
	condition.test = CombatCondition.Test.ALL
	condition.children.append(CombatCondition.new())
	skill.activation_requirement = condition
	issues = Diagnostics.inspect_root(skill)
	t.check(issues[0].path == "$.activation_requirement.children[0].value","Nested activation condition identifies missing value")
	var status := StatusDefinition.new()
	status.id = &"review"
	status.title = "Review"
	var rule := TriggeredReaction.new()
	rule.trigger = CombatReaction.Hook.AFTER_HIT
	rule.key = &"same"
	rule.effects = [HealEffect.new()]
	status.reactions = [rule,rule.duplicate(true)]
	issues = Diagnostics.inspect_root(status)
	t.check(issues.any(func(issue): return issue.paths == ["$.reactions[0].key","$.reactions[1].key"]),"Both reaction keys linked")
	status.reactions.pop_back()
	rule.effects[0].amount_parameter.formula = EffectFormula.new()
	issues = Diagnostics.inspect_root(status)
	t.check(issues.any(func(issue): return issue.path == "$.reactions[0].effects[0].amount_parameter.formula.terms"),"Nested status reaction formula")
	var ai := SkillRule.new()
	ai.skill = skill
	var rank := TargetRanking.new()
	rank.kind = TargetRanking.Kind.HIGHEST_QUERY
	rank.query = StatusQuery.new()
	rank.query.minimum_seconds = 5
	rank.query.maximum_seconds = 1
	ai.rankings = [rank]
	issues = Diagnostics.inspect_root(ai)
	t.check(issues[0].paths == ["$.rankings[0].query.minimum_seconds","$.rankings[0].query.maximum_seconds"],"Both invalid query bounds linked")

func _files(t) -> void:
	var prefix := "res://.godot/workbench-%s-" % Time.get_ticks_usec()
	var a := Document.new(Venom, prefix + "skill.tres")
	var b := Document.new(Fire, prefix + "style.tres")
	t.check(a.edit(a.draft, &"visual", b.draft), "Link new file")
	var result := Store.save([a,b])
	t.check(result.is_empty() and not a.dirty() and not b.dirty(), "Save linked drafts " + str(result))
	if result: return
	t.check(a.edit(a.draft.effects[0].hit.amount_parameter, &"base", 77.0), "Local fields editable after saving")
	a.undo()
	var restored := ResourceLoader.load(a.path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as SkillDefinition
	t.check(restored.visual.resource_path == b.path, "Link remains external")
	var original := FileAccess.get_sha256(a.path)
	var invalid := SkillVisual.new()
	invalid.power = -1
	var broken_path := prefix + "broken.tres"
	t.check(ResourceSaver.save(invalid, broken_path) == OK, "Write stale dependency fixture")
	var stale := SkillVisual.new()
	stale.set_path_cache(broken_path)
	a.edit(a.draft, &"visual", stale)
	b.edit(b.draft, &"power", 0.73)
	var before_style := FileAccess.get_sha256(b.path)
	var rollback := Store.save([b,a])
	t.check(rollback.size() > 0 and rollback[0].contains("after reload") and FileAccess.get_sha256(a.path) == original and FileAccess.get_sha256(b.path) == before_style, "Invalid disk dependency restores both files " + str(rollback))
	a.undo()
	b.undo()
	DirAccess.remove_absolute(broken_path)
	t.check(a.edit(a.draft, &"title", "Changed"), "Update saved draft")
	t.check(Store.save([a], b.path).size() > 0 and FileAccess.get_sha256(a.path) == original and a.dirty(), "Failed catalog check leaves files alone")
	var duplicate := Document.new(Venom)
	duplicate.edit(duplicate.draft, &"id", &"fireball")
	t.check(not Store.validate_catalog(Catalog, {duplicate.path: duplicate}).is_empty() and Venom.id == &"venom_strike", "Staged duplicate ID rejected without changing the catalog")
	t.check(Store.save([a], Catalog.resource_path).is_empty() and not a.dirty(), "Save after rollback")
	t.check(Document.open(a.path).draft.title == "Changed", "Fresh reopen")
	t.check(a.undo() and a.dirty() and a.redo() and not a.dirty(), "Saved history marker")
	t.check(a.edit(a.draft, &"title", "") and not Store.save([a]).is_empty(), "Block invalid save")
	a.undo()
	var other := Document.new(restored)
	b.edit(b.draft, &"power", 0.81)
	a.edit(a.draft, &"title", "New name")
	t.check(Store.save([a]).is_empty(), "External edit")
	other.edit(other.draft, &"title", "Stale")
	var previous := FileAccess.get_sha256(b.path)
	t.check(not Store.save([b,other]).is_empty() and FileAccess.get_sha256(b.path) == previous, "Conflict blocks whole batch")
	for path in [a.path,b.path]: DirAccess.remove_absolute(path)
	var copy := prefix + "uid.tres"
	var uid := ResourceUID.create_id()
	var text := FileAccess.get_file_as_string(Venom.resource_path)
	var output := FileAccess.open(copy, FileAccess.WRITE)
	output.store_string(text.replace(ResourceUID.id_to_text(ResourceLoader.get_resource_uid(Venom.resource_path)), ResourceUID.id_to_text(uid)))
	output.close()
	var unique = Document.open(copy)
	unique.edit(unique.draft, &"title", "UID check")
	var errors := Store.save([unique])
	t.check(errors.is_empty() and FileAccess.open(copy, FileAccess.READ).get_line().contains(ResourceUID.id_to_text(uid)), "Retain existing UID " + str(errors))
	DirAccess.remove_absolute(copy)
