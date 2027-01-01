@tool
extends RefCounted

const Session = preload("res://addons/skill_workbench/session.gd")
const Store = Session.Store
const Document = Session.Document
const Review = Store.Registration
const Catalog = preload("res://content/catalog.tres")

# Simulate a successful write that lost the appended link. The store must
# restore both files even after all preflight checks passed.
class LostAppend extends Review:
	func stage(temp: String) -> Error:
		return DirAccess.copy_absolute(_catalog.path,temp)

func run(t) -> void:
	var folder := "res://.godot/register-%s-%s/" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder+"catalog.tres"
	var live_hash := FileAccess.get_sha256(Session.CATALOG)
	DirAccess.copy_absolute(Session.CATALOG,path)
	ResourceSaver.set_uid(path,ResourceUID.create_id())
	_standalone(t,folder,path)
	_linked(t,folder,folder+"linked.tres")
	_cached_consumer(t,folder,folder+"cache.tres")
	_status_cycle(t,folder)
	_inactive(t,folder,folder+"inactive.tres")
	t.check(FileAccess.get_sha256(Session.CATALOG) == live_hash and not Catalog.statuses.any(func(s): return s.id == &"registration_test"),"Registration never mutates the live fixture or cached catalog")
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+file)
	DirAccess.remove_absolute(folder)

func _inactive(t, folder: String, path: String) -> void:
	var catalog := ContentCatalog.new()
	catalog.progression = Catalog.progression
	catalog.loadout = Catalog.loadout
	catalog.statuses.append(Catalog.statuses[0])
	t.check(ResourceSaver.save(catalog,path) == OK,"Write dependency fixture")
	var parent := Document.new(StatusDefinition.flag(&"parent"),folder+"parent.tres")
	var child := Document.new(StatusDefinition.flag(&"preserved"),folder+"preserved.tres")
	var condition := _link(child.draft)
	var input := condition.value
	input.query = StatusQuery.new()
	input.query.status = child.draft
	input.field = CombatValue.Field.HP
	parent.draft.attack_condition = condition
	var reaction := TriggeredReaction.new()
	reaction.key = &"reaction"
	reaction.trigger = CombatReaction.Hook.AFTER_HIT
	reaction.status = child.draft
	var consume := ConsumeStatusEffect.new()
	consume.triggering_only = true
	consume.query = input.query
	reaction.effects.append(consume)
	parent.draft.reactions.append(reaction)
	var docs := [parent,child]
	var review := Review.new(path,docs)
	review.selected.append(parent.path)
	t.check(not review.selection_errors() and review.users[child.path].size() == 4 and review.users[child.path].all(func(line): return line.begins_with("Inactive")),"Keep every dormant occurrence visible without requiring registration")
	for field in [CombatValue.Field.QUERY,CombatValue.Field.STACKS,CombatValue.Field.SHORTEST,CombatValue.Field.LONGEST]:
		parent.edit(input,&"field",field)
		var active := Review.new(path,docs)
		active.selected.append(parent.path)
		t.check(active.selection_errors() and active.users[child.path].filter(func(line): return line.begins_with("Active")).size() == 1,"One active occurrence requires the shared dependency for " + CombatValue.Field.keys()[field])
		parent.undo()
	review = Review.new(path,docs)
	review.selected.append(parent.path)
	var result := Store.save(docs,path,review)
	t.check(not result,"Register only the parent when all references are dormant " + str(result))
	if result: return
	var saved: ContentCatalog = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	var reopened: Document = Document.open(parent.path)
	var value: CombatValue = reopened.draft.attack_condition.value
	t.check(saved.statuses.size() == 2 and not saved.validate() and value.query.status.resource_path == child.path and value.status == value.query.status,"Reload preserves inactive links without catalog entries")
	reopened.edit(value,&"field",CombatValue.Field.QUERY)
	t.check("unknown Attack condition status" in str(Store.save([reopened],path)),"Reactivated query requires its status in the catalog")
	reopened.undo()
	reopened.edit(reopened.draft.reactions[0],&"trigger",CombatReaction.Hook.STATUS_ENDED)
	t.check("trigger status not registered" in str(Store.save([reopened],path)),"End hook activates its status filter")
	reopened.undo()
	reopened.edit(reopened.draft.reactions[0].effects[0],&"triggering_only",false)
	t.check("payload status not registered" in str(Store.save([reopened],path)),"Consumption query becomes required when enabled")
	var group := CombatCondition.new()
	group.test = CombatCondition.Test.ALL
	group.value = input
	input.field = CombatValue.Field.STACKS
	group.children.append(_link(Catalog.statuses[0]))
	var adapter := CombatConditionAdapter.new()
	adapter.condition = group
	t.check(adapter.referenced_statuses() == [Catalog.statuses[0]],"AI group ignores its preserved comparison")
	var branch := ConditionalEffect.new()
	branch.status = child.draft
	branch.condition = group
	branch.check = ConditionalEffect.Check.CONDITION
	t.check(ContentCatalog.Usage.effect_statuses(branch) == [Catalog.statuses[0]],"Condition ignores preserved prior status")
	branch.check = ConditionalEffect.Check.PRIOR_ABSENT
	t.check(ContentCatalog.Usage.effect_statuses(branch) == [child.draft],"Prior check ignores preserved condition")
	var term := FormulaTerm.new()
	term.value = input
	var param := ScalableParameter.new()
	param.formula = EffectFormula.new()
	param.formula.terms.append(term)
	t.check(param.dependencies() == [child.draft],"Formula reads the selected status")
	input.field = CombatValue.Field.HP
	t.check(not param.dependencies(),"HP formula ignores preserved status and query")

func _standalone(t, folder: String, path: String) -> void:
	var original := FileAccess.get_file_as_string(path)
	var doc := Document.new(StatusDefinition.flag(&"registration_test"), folder+"saved.tres")
	t.check(not Store.save([doc],path) and FileAccess.get_file_as_string(path) == original,"Normal save leaves catalog untouched")
	var saved_hash := FileAccess.get_sha256(doc.path)
	var review := Review.new(path,[doc])
	t.check(review.candidates.keys() == [doc.path] and not review.selected and not review.writes,"Review already saved unregistered status")
	t.check(not Store.save([doc],path,review).is_empty() and FileAccess.get_file_as_string(path) == original,"Empty registration rejected")
	review.selected.append(doc.path)
	doc.edit(doc.draft,&"title","Changed")
	t.check(not Store.save([doc],path,review).is_empty() and FileAccess.get_sha256(doc.path) == saved_hash,"Stale draft review rejected")
	doc.undo()
	review = Review.new(path,[doc])
	review.selected.append(doc.path)
	var changed := FileAccess.open(path,FileAccess.READ_WRITE)
	changed.seek_end()
	changed.store_string("\n")
	changed.close()
	t.check(not Store.save([doc],path,review).is_empty() and FileAccess.get_file_as_string(path) == original+"\n","Changed catalog preserved")
	review = Review.new(path,[doc])
	review.selected.append(doc.path)
	var errors := Store.save([doc],path,review)
	t.check(not errors and FileAccess.get_sha256(doc.path) == saved_hash,"Register without rewriting clean file " + str(errors))
	if errors: return
	var after := FileAccess.get_file_as_string(path)
	var before_lines := original.split("\n")
	for line in before_lines:
		if line.begins_with("statuses = "):
			after = after.replace(line.trim_suffix("])") + ', ExtResource("statuses_registration_test")])',line)
	after = after.replace('[ext_resource type="Resource" path="%s" id="statuses_registration_test"]\n' % doc.path,"")
	t.check(after == original+"\n","Only external declaration and status array change, including UID and order")
	var live: ContentCatalog = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	t.check(live.statuses.size() == Catalog.statuses.size()+1 and live.statuses.back().resource_path == doc.path and not live.validate(),"Catalog round trip with registered identity")
	var hash := FileAccess.get_sha256(path)
	var again := Review.new(path,[doc])
	t.check(not again.candidates,"Registered status no longer offered")
	var duplicate := Document.new(doc.draft,folder+"duplicate.tres")
	review = Review.new(path,[duplicate])
	review.selected.append(duplicate.path)
	t.check(not Store.save([duplicate],path,review).is_empty() and not FileAccess.file_exists(duplicate.path) and FileAccess.get_sha256(path) == hash,"Duplicate status ID rejected atomically")
	var broken := Document.new(StatusDefinition.flag(&"broken_registration"),folder+"broken.tres")
	var invalid := SkillVisual.new()
	invalid.power = -1
	var bad_path := folder+"invalid.tres"
	ResourceSaver.save(invalid,bad_path)
	var stale := SkillVisual.new()
	stale.set_path_cache(bad_path)
	broken.edit(broken.draft,&"visual",stale)
	review = Review.new(path,[broken])
	review.selected.append(broken.path)
	errors = Store.save([broken],path,review)
	t.check(errors and "Invalid visual" in str(errors) and FileAccess.get_sha256(path) == hash and not FileAccess.file_exists(broken.path) and broken.dirty(),"Reject stale visual on disk before installation " + str(errors))
	broken.undo()
	review = LostAppend.new(path,[broken])
	review.selected.append(broken.path)
	errors = Store.save([broken],path,review)
	t.check(errors and "on reload" in str(errors) and FileAccess.get_sha256(path) == hash and not FileAccess.file_exists(broken.path) and broken.dirty(),"Rollback catalog and new status on reload failure " + str(errors))

func _cached_consumer(t, folder: String, path: String) -> void:
	var poison: StatusDefinition = load("res://content/statuses/poison.tres")
	var original := SkillDefinition.new()
	original.id = &"periodic"
	original.title = "Periodic"
	var effect := DamageOverTimeEffect.new()
	effect.status = poison
	original.effects.append(effect)
	var skill := Document.new(original,folder+"periodic.tres")
	t.check(not Store.save([skill]),"Write periodic skill")
	var catalog := ContentCatalog.new()
	catalog.loadout = Catalog.loadout
	catalog.progression = Catalog.progression
	catalog.statuses.append(poison)
	catalog.skills.append(load(skill.path))
	t.check(ResourceSaver.save(catalog,path) == OK,"Keep the old applying skill cached")
	var fork := Document.new(poison,folder+"fork.tres")
	fork.draft.id = &"fork"
	skill.edit(skill.draft.effects[0],&"status",fork.draft)
	var review := Review.new(path,[skill,fork])
	review.selected.append(fork.path)
	var result := Store.save([skill,fork],path,review)
	t.check(not result and catalog.skills[0].effects[0].status == poison,"Register the fork without replacing cached resources " + str(result))
	if result: return
	var before := FileAccess.get_sha256(fork.path)
	var none: Array[StatusBehavior] = []
	fork.edit(fork.draft,&"behaviors",none)
	result = Store.save([fork],path)
	t.check("Expected a periodic damage status" in str(result) and fork.dirty() and FileAccess.get_sha256(fork.path) == before,"Standalone edit checks the actual registered skill on disk")
	fork.undo()
	fork.edit(fork.draft,&"title","Updated fork")
	t.check(not Store.save([fork],path),"A compatible change remains saveable")
	var duplicate := Document.new(StatusDefinition.flag(&"updated_id"),folder+"duplicate_fork.tres")
	var cached: StatusDefinition = load(fork.path)
	fork.edit(fork.draft,&"id",&"updated_id")
	t.check(not Store.save([fork],path) and cached.id == &"fork","Keep previously loaded ID cached")
	review = Review.new(path,[duplicate])
	review.selected.append(duplicate.path)
	t.check(review.selection_errors() and Store.save([duplicate],path,review) and not FileAccess.file_exists(duplicate.path),"Review checks current status IDs on disk")

func _link(status: StatusDefinition) -> CombatCondition:
	var condition := CombatCondition.new()
	condition.value = CombatValue.new()
	condition.value.field = CombatValue.Field.STACKS
	condition.value.status = status
	return condition

func _status_cycle(t, folder: String) -> void:
	var a := Document.new(StatusDefinition.flag(&"alpha"),folder+"alpha.tres")
	var b := Document.new(StatusDefinition.flag(&"beta"),folder+"beta.tres")
	t.check(not Store.save([a,b]),"Create isolated status pair")
	var before := [FileAccess.get_sha256(a.path),FileAccess.get_sha256(b.path)]
	a.edit(a.draft,&"attack_condition",_link(load(b.path)))
	b.edit(b.draft,&"attack_condition",_link(a.draft))
	var issues := Store.inspect([a,b])
	t.check(not a.problems() and not b.problems() and issues.has(b) and issues[b][0].path == "$.attack_condition.value.status","Locate closing edge by canonical status path")
	t.check(Store.project(a.draft,[a,b]) == null and Store.project(b.draft,[b,a]) == null,"Block cyclic preview from either root")
	var result := Store.save([a,b])
	t.check("Circular reference" in str(result) and before == [FileAccess.get_sha256(a.path),FileAccess.get_sha256(b.path)],"Reject cyclic save before replacing either file")
	b.undo()
	t.check(not Store.save([a,b]),"Undo breaks the cycle")
	b.redo()
	t.check("Circular reference" in str(Store.save([b])),"A saved intermediate status also participates in cycle detection")

func _linked(t,folder: String,path: String) -> void:
	var catalog := ContentCatalog.new()
	catalog.progression = Catalog.progression
	catalog.loadout = Catalog.loadout
	var initial: StatusDefinition = Catalog.statuses[0]
	catalog.statuses.append(initial)
	var original := SkillDefinition.new()
	original.id = &"linked_registration"
	original.title = "Linked"
	var apply := ApplyStatusEffect.new()
	apply.status = initial
	original.effects.append(apply)
	var skill := Document.new(original,folder+"linked_skill.tres")
	t.check(not Store.save([skill]),"Write isolated skill fixture")
	catalog.skills.append(skill.draft)
	t.check(ResourceSaver.save(catalog,path) == OK,"Write isolated catalog")
	var grant := Document.new(Session.starter_empowerment(),folder+"grant.tres")
	grant.draft.id = &"grant"
	grant.draft.title = "Grant"
	var child := Document.new(StatusDefinition.flag(&"child"),folder+"child.tres")
	var reaction := TriggeredReaction.new()
	reaction.key = &"on_hit"
	reaction.trigger = CombatReaction.Hook.AFTER_HIT
	var payload := ApplyStatusEffect.new()
	payload.status = child.draft
	reaction.effects.append(payload)
	grant.draft.reactions.append(reaction)
	skill.edit(skill.draft.effects[0],&"status",grant.draft)
	var docs := [skill,grant,child]
	var before := FileAccess.get_sha256(skill.path)
	t.check(not Store.save(docs,path).is_empty() and FileAccess.get_sha256(skill.path) == before,"Existing skill cannot link unregistered drafts through ordinary save")
	var review := Review.new(path,docs)
	t.check(review.candidates.size() == 2 and "$.reactions[0].effects[0].status" in str(review.users.get(child.path)),"Discover nested status dependencies")
	review.selected.append(grant.path)
	t.check(not Store.save(docs,path,review).is_empty() and not FileAccess.file_exists(child.path),"Incomplete selection cannot publish missing dependencies")
	review.selected.append(child.path)
	var result := Store.save(docs,path,review)
	t.check(not result and not skill.dirty() and not grant.dirty() and not child.dirty(),"Atomic registration with existing skill and nested dependency " + str(result))
	if result: return
	var saved: ContentCatalog = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	t.check(saved.statuses.size() == 3 and saved.statuses[1] is EmpowermentDefinition and saved.statuses[2].id == &"child","Append in reviewed order without changing resource types")
	var reopened: Document = Document.open(skill.path)
	t.check(reopened.draft.effects[0].status.resource_path == grant.path and not Store.validate_catalog(saved,{skill.path:reopened}),"Reopen and validate changed references")
	var loose := Document.new(StatusDefinition.flag(&"loose"),folder+"loose.tres")
	var other := Document.new(StatusDefinition.flag(&"other"),folder+"other.tres")
	t.check(not Store.save([loose]),"Save a loose status for AI reference")
	var rule := SkillRule.new()
	rule.skill = reopened.draft
	rule.rankings[0].kind = TargetRanking.Kind.MISSING_STATUS
	rule.rankings[0].status = loose.draft
	var ai := Document.new(rule,folder+"ai.tres")
	var batch := [ai,other]
	review = Review.new(path,batch)
	t.check(review.candidates.has(loose.path) and review.candidates.has(other.path) and not review.candidates.has(grant.path),"Review saved AI-only references and exclude registered files")
	review.selected.append(loose.path)
	var changed := FileAccess.open(loose.path,FileAccess.READ_WRITE)
	changed.seek_end()
	changed.store_string("\n")
	changed.close()
	t.check(not Store.save(batch,path,review).is_empty() and not FileAccess.file_exists(other.path),"Conflict on a clean referenced status blocks all writes")
	review = Review.new(path,batch)
	review.selected.append(loose.path)
	result = Store.save(batch,path,review)
	saved = ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	t.check(not result and saved.statuses.size() == 4 and saved.statuses.back().id == &"loose" and FileAccess.file_exists(other.path) and not saved.reserve,"Only selected statuses register, other drafts save without publishing AI " + str(result))
