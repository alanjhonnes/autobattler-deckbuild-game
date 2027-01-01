@tool
extends RefCounted

const Session = preload("res://addons/skill_workbench/session.gd")
const Screen = preload("res://addons/skill_workbench/screen.gd")
const Catalog = preload("res://content/catalog.tres")
const Venom = preload("res://content/skills/venom_strike.tres")
const Barrier = preload("res://content/skills/arcane_barrier.tres")

func run(t, exercise_controls := true) -> bool:
	for kind in SkillTypeRegistry.IDS + [&""]:
		var session := Session.new()
		session.create("sample_skill", "Sample", SkillTypeRegistry.bit(kind))
		var draft: SkillDefinition = session.skill.draft
		t.check(draft.type_flags == SkillTypeRegistry.bit(kind), "Exact authored type " + kind)
		t.check(session.rule.draft.skill == draft, "AI links to the draft")
		for doc in session.documents():
			var issues := doc.problems()
			t.check(issues.is_empty(), String(kind) + " starter " + doc.path + str(issues))
		if kind == &"imbuement":
			t.check(session.rule.draft.conditions[0].slot == &"imbuement" and session.rule.draft.rankings[0].kind == TargetRanking.Kind.FASTEST_WEAPON, "Imbuement AI starter")
	t.check(Session.valid_id("my_skill") and not Session.valid_id("../overwrite") and not Session.valid_id("New Skill"), "Safe IDs")
	var shared := Session.new()
	shared.open_file(Venom.resource_path, Catalog)
	var poison: StatusDefinition = Venom.effects[0].on_hit[0].status
	var linked: Session.Document = Session.Document.open(poison.resource_path)
	shared.statuses.append(linked)
	t.check(not shared.dirty(), "Opening a linked file does not dirty a skill")
	linked.edit(linked.draft, &"duration", poison.duration + 3.0)
	t.check(shared.preview_skill().effects[0].on_hit[0].status.duration == poison.duration + 3.0 and not shared.skill.dirty(), "Preview linked draft without changing skill")
	var fork := shared.status_draft(poison,"review_copy")
	t.check(fork.draft.duration == linked.draft.duration and fork.draft != linked.draft,"Fork from open status edits")
	var application: ApplyStatusEffect = shared.skill.draft.effects[0].on_hit[0]
	shared.skill.edit(application,&"status",fork.draft)
	t.check(shared.detached_edits() == [linked] and linked not in shared.documents(),"Detached edit listed separately")
	shared.skill.undo()
	t.check(shared.detached_edits().is_empty(),"Undo reconnects original and excludes untouched fork")
	var branch := Session.weapon_hit()
	branch.key = &"branch"
	branch.hit.key = &"impact"
	var payload := HealEffect.new()
	payload.key = &"impact_2"
	branch.on_hit = [payload,payload]
	var sample := SkillDefinition.new()
	sample.effects = [branch]
	var document := Session.Document.new(sample)
	var clone := document.copy_branch(document.draft.effects[0]) as HitEffect
	t.check(clone.key == &"branch_2" and clone.hit.key == &"impact_3" and clone.on_hit[0].key == &"impact_2_2","Nested copy avoids reserved suffixes")
	t.check(clone.on_hit[0] == clone.on_hit[1] and clone.hit != document.draft.effects[0].hit,"Copy preserves internal aliases")
	var curve := Screen.Fields.ScalingPreview.new()
	var hit := DamageEffect.new()
	hit.weapon_mode = true
	hit.amount_parameter.base = 12.5
	hit.amount_parameter.scaling = AttributeScaling.new()
	hit.amount_parameter.scaling.weights = {&"Strength":1.0}
	curve.setup(hit,hit.amount_parameter,"Weapon damage (%)",{})
	t.check(curve.chart.series.Strength.size() == Screen.Fields.ScalingPreview.Progression.prices.size()+1 and is_equal_approx(curve.chart.series.Strength[1],13.75),"Editor and runtime chart preserve weapon percentages through max rank")
	curve.free()
	_status_schema(t)
	preload("status_registration_test.gd").new().run(t)
	_status_foundations(t)
	_convert(t)
	_round_trip(t)
	if exercise_controls: _screen(t)
	return true

func _status_schema(t) -> void:
	for node in [StatusDefinition.new(),EmpowermentDefinition.new(),TriggeredReaction.new()]:
		var groups := Screen.Fields.StatusForms.REACTION if node is TriggeredReaction else Screen.Fields.StatusForms.SECTIONS
		var names := []
		for group in groups: names.append_array(groups[group])
		for info in node.get_property_list():
			if not (info.usage & PROPERTY_USAGE_STORAGE and info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			if info.name in ["reactions","effects"]: continue
			t.check(names.count(String(info.name)) == 1,"One form for " + info.name)
	for source in Catalog.statuses:
		var doc := Session.Document.new(source)
		t.check(not doc.problems(),"Status forms accept " + source.title)
	var rule := TriggeredReaction.new()
	var forms := Screen.Fields.StatusForms
	t.check(not forms.visible_field(rule,&"status") and not forms.visible_field(rule,&"health_threshold"),"Hide unused event settings")
	rule.trigger = CombatReaction.Hook.HEALTH_CROSSING
	t.check(forms.visible_field(rule,&"health_threshold") and forms.visible_field(rule,&"crossing_up"),"Health crossing settings")
	rule.conditions.append(TriggeredReaction.Condition.PRESENT)
	t.check(forms.visible_field(rule,&"status"),"Presence filters require a status")
	rule.trigger = CombatReaction.Hook.STATUS_ENDED
	t.check(forms.visible_field(rule,&"self_end_only") and not forms.visible_field(rule,&"once_per_action"),"End event controls")
	rule.self_end_only = true
	rule.trigger = CombatReaction.Hook.STATUS_APPLIED
	t.check(forms.visible_field(rule,&"self_end_only") and forms.visible_field(rule,&"ailment_source"),"Keep invalid end filter editable")

func _status_foundations(t) -> void:
	var original: StatusDefinition = load("res://content/statuses/doom.tres")
	var session := Session.new()
	session.folder = "res://.godot/"
	DirAccess.make_dir_recursive_absolute(session.folder+"statuses")
	session.create_status("doom_copy_%s" % Time.get_ticks_usec(),"Copy",original)
	var doc := session.primary()
	var status: StatusDefinition = doc.draft
	t.check(session.documents() == [doc] and not session.skill and not session.rule,"Standalone status needs no skill or AI")
	var parameter: ScalableParameter = status.reactions[0].effects[0].amount_parameter
	t.check(parameter != original.description_values[0] and status.description_values[0] == parameter,"Status duplicate keeps only internal binding")
	t.check(doc.edit(parameter,&"base",123.0) and "123" in status.description and "123" not in original.description,"Live bound description stays local")
	var empty: Array[TriggeredReaction] = []
	doc.edit(status,&"reactions",empty)
	t.check(doc.problems().any(func(p): return p.path == "$.description_values[0]"),"Orphaned description identifies its binding")
	doc.undo()
	doc.edit(status,&"description_template","{1} {duration} {potency}")
	t.check(doc.problems().size() == 2,"Missing and unused numeric placeholders")
	doc.undo()
	t.check(session.save().is_empty(),"Save standalone status")
	if FileAccess.file_exists(doc.path):
		var reopened := Session.new()
		reopened.open_file(doc.path,Catalog)
		var saved: StatusDefinition = reopened.primary().draft
		t.check(not reopened.dirty() and saved.description_values[0] == saved.reactions[0].effects[0].amount_parameter and "123" in saved.description,"Reload preserves parameter identity")
		DirAccess.remove_absolute(doc.path)
	var empowerment := Session.starter_empowerment()
	var empowered := Session.new()
	empowered.folder = session.folder
	empowered.create_status("empowered_%s" % Time.get_ticks_usec(),"Empowered",empowerment)
	var grant: EmpowermentDefinition = empowered.primary().draft
	var bonus := grant.bonuses[0]
	bonus.percent_parameter = ScalableParameter.new(35.0)
	bonus.percent_parameter.scaling = AttributeScaling.new()
	bonus.percent_parameter.scaling.step_ranks = 0
	t.check(empowered.primary().problems().any(func(issue): return issue.path == "$.bonuses[0].percent_parameter.scaling.step_ranks"),"Locate invalid empowerment scaling")
	bonus.percent_parameter.scaling = null
	grant.description_template = "Gain {0}%"
	grant.description_values.append(bonus.percent_parameter)
	grant.behaviors.append(MitigationBehavior.new())
	grant.behaviors[0].consume = true
	grant.stat_modifiers.append(StatusDefinition.Modifier.new())
	grant.stat_modifiers[0].value_parameter = ScalableParameter.new(4.0)
	t.check(not empowered.save(),"Save standalone empowerment with multiple sections")
	if FileAccess.file_exists(empowered.primary().path):
		var loaded: EmpowermentDefinition = Session.Document.open(empowered.primary().path).draft
		t.check(loaded.bonuses[0].percent_parameter == loaded.description_values[0] and loaded.description == "Gain 35%" and loaded.behaviors[0].consume and loaded.stat_modifiers[0].value == 4.0,"Status sections survive reload with bindings")
		DirAccess.remove_absolute(empowered.primary().path)
	var regen: Session.Document = Session.Document.open("res://content/statuses/renewing_light.tres")
	regen.edit(regen.draft,&"duration",0.0)
	t.check(regen.problems().any(func(p): return p.path == "$.duration") and regen.undo() and not regen.problems(),"Regeneration requires a positive denominator")
	var skill := Session.new()
	skill.create("sample","Sample",SkillTypeRegistry.bit(&"attack"))
	var pending := skill.status_draft(original,"pending")
	var query := StatusQuery.new()
	skill.rule.draft.rankings[0].query = query
	skill.rule.edit(query,&"status",pending.draft)
	t.check(pending in skill.documents() and skill.status_choices([original]).has(pending.draft),"AI query alone links an unsaved status")
	var nested := skill.status_draft(original,"nested")
	var effect := ApplyStatusEffect.new()
	effect.status = nested.draft
	pending.draft.reactions[0].effects.append(effect)
	t.check(nested in skill.documents(),"Reaction follows transitive status links")
	skill.rule.undo()
	t.check(pending not in skill.documents() and nested not in skill.documents() and pending.draft in skill.status_choices([]),"Undo detaches drafts but keeps them selectable")

func _convert(t) -> void:
	var session := Session.new()
	session.open_file(Barrier.resource_path, Catalog)
	var skill: SkillDefinition = session.skill.draft
	var duration := skill.cast_time_parameter
	var effect := skill.effects[0]
	var flash := SkillTypeRegistry.bit(&"flash_enchantment")
	var plan := session.conversion(flash)
	t.check(not plan.conflict and not session.dirty(), "Conversion review is read-only")
	t.check(session.skill.apply_changes("Types", plan.changes), "Change type")
	t.check(skill.timing == SkillDefinition.Timing.INSTANT and skill.targeting.pattern == TargetSelector.Pattern.SELF, "Flash requirements")
	t.check(skill.cast_time_parameter == duration and skill.effects[0] == effect and not session.skill.problems(), "Keep the payload and dormant cast")
	t.check(session.conversion(flash | SkillTypeRegistry.bit(&"signet")).conflict, "Reject mixed spell and signet")
	t.check(not session.conversion(SkillTypeRegistry.bit(&"seal") | SkillTypeRegistry.bit(&"curse")).conflict, "Valid combination")
	t.check(session.skill.undo() and skill.type_flags == Barrier.type_flags and skill.targeting.pattern == Barrier.targeting.pattern and not session.dirty(), "One conversion undo")
	t.check(Barrier.timing == SkillDefinition.Timing.CAST, "Original unmodified")

func _round_trip(t) -> void:
	var folder := "res://.godot/editor-test-%s-%s/" % [OS.get_process_id(), Time.get_ticks_usec()]
	for dir in ["skills","statuses","ai"]:
		DirAccess.make_dir_recursive_absolute(folder + dir)
	var session := Session.new()
	session.folder = folder
	session.create("trial", "Trial", SkillTypeRegistry.bit(&"imbuement"))
	var status: Session.Document = session.statuses[0]
	var trigger := TriggeredReaction.new()
	trigger.key = &"third"
	trigger.trigger = CombatReaction.Hook.AFTER_HIT
	trigger.every = 3
	trigger.effects.append(HealEffect.new())
	t.check(status.insert(status.draft, &"reactions", trigger), "Add a reaction to owned status")
	var result := session.save()
	t.check(result.is_empty() and not session.dirty(), "Save three linked drafts " + str(result))
	if not result:
		var reopened := Session.new()
		reopened.folder = folder
		reopened.open_file(session.skill.path, Catalog)
		t.check(reopened.skill.draft.effects[0].status.reactions[0].every == 3, "Reaction survived reload")
		t.check(reopened.rule != null and reopened.rule.draft.skill.resource_path == session.skill.path, "Unregistered AI companion")
		reopened.statuses.append(Session.Document.open(status.path))
		var edited := reopened.statuses[0]
		edited.edit(edited.draft,&"duration",17.0)
		var effects: Array[SkillEffect] = [DamageEffect.new()]
		reopened.skill.edit(reopened.skill.draft,&"type_flags",0)
		reopened.skill.edit(reopened.skill.draft,&"effects",effects)
		var original := FileAccess.get_sha256(status.path)
		t.check(reopened.save().is_empty() and not reopened.skill.dirty() and reopened.dirty(),"Linked-only save retains detached edits")
		t.check(FileAccess.get_sha256(status.path) == original and reopened.detached_edits() == [edited],"No detached write without explicit inclusion")
		t.check(reopened.save(true).is_empty() and not reopened.dirty() and Session.Document.open(status.path).draft.duration == 17.0,"Save detached edits explicitly")
		for doc in session.documents(): DirAccess.remove_absolute(doc.path)
		for dir in ["skills","statuses","ai"]: DirAccess.remove_absolute(folder + dir)
		DirAccess.remove_absolute(folder)

func _screen(t) -> void:
	var screen := Screen.new()
	screen.hide()
	t.root.add_child(screen)
	t.check(not screen.session and screen.commands.get_child(-1).disabled, "Session actions disabled before first show")
	screen._save_dialog()
	screen.show()
	t.check(screen.session != null and screen.current_doc != null and not screen.commands.get_child(-1).disabled, "First show initializes a hidden screen")
	if not screen.session:
		screen.free()
		return
	for copy in [false,true]:
		screen._new_dialog(copy)
		var dialog := screen.get_child(-1) as ConfirmationDialog
		t.check(dialog.size.y <= screen.get_viewport_rect().size.y and dialog.size.y <= 400, "Wrapped hints keep creation dialog compact")
		t.check(dialog.get_ok_button().text == "Create draft" and dialog.get_cancel_button().visible, "Creation actions available")
		dialog.free()
	t.check(screen.list.item_count >= Catalog.skills.size(), "All skills visible without search")
	screen._filter("poison")
	t.check(screen.list.item_count > 0 and screen.list.item_count < screen.library.size(), "Relationship search")
	screen.open_skill(Venom.resource_path)
	t.check(screen.start_draft("test_drain", "Test Drain", 0, true).is_empty(), "Duplicate Venom Strike")
	var active := screen.session
	screen.hide()
	screen.show()
	t.check(screen.session == active and screen.session.dirty(), "Switching editor tabs retains the unsaved draft")
	screen._select_path("Skill.effects[0].on_damage_self")
	for button in screen.form.get_children():
		if button is Button and button.text.contains("25%"): button.pressed.emit()
	screen._render()
	var group: HitEffect = screen.session.skill.draft.effects[0]
	t.check(group.on_damage_self.size() == 1 and group.on_damage_self[0].amount == 25 and Venom.effects[0].on_damage_self.is_empty(), "Click recovery recipe without changing original")
	t.check(screen.summary.get_parsed_text().contains("25%"), "Generated preview updates")
	screen._history(false)
	t.check(group.on_damage_self.is_empty(), "Undo from editor")
	screen._render()
	screen._select_path("AI.conditions")
	var original_count: int = screen.session.rule.draft.conditions.size()
	for item in screen.form.get_children():
		if item is Button and "Status Window" in item.text: item.pressed.emit()
	t.check(screen.session.rule.draft.conditions.size() == original_count + 1, "AI conditions appear and can be inserted")
	screen._render()
	screen._load(Barrier.resource_path)
	for item in screen.form.find_children("*", "Button", true, false):
		if item.text == "Flash Enchantment": item.pressed.emit()
	var dialogs := screen.find_children("*", "ConfirmationDialog", false, false)
	t.check(dialogs.size() == 1 and not screen.session.dirty(), "Show conversion review before changing the skill")
	if dialogs:
		dialogs[0].hide()
		dialogs[0].confirmed.emit()
		t.check(screen.session.skill.draft.timing == SkillDefinition.Timing.INSTANT, "Confirm conversion")
	t.check(screen.start_draft("demo_weapon", "Demo Weapon", SkillTypeRegistry.bit(&"imbuement"), false).is_empty(), "Open the imbuement starter")
	var starter := Session.status_key(screen.session.statuses[0])
	screen._select_path(starter+".reactions")
	for item in screen.form.get_children():
		if item is Button and "third attack" in item.text: item.pressed.emit()
	screen._render()
	var status: StatusDefinition = screen.session.statuses[0].draft
	t.check(status.reactions.size() == 1 and status.reactions[0].every == 3 and status.reactions[0].effects[0].override_types, "Third hit recipe clears carried types on Blind")
	t.check(screen.summary.get_parsed_text().contains("every 3"), "Show triggered effects in preview")
	screen._select_path("Skill.effects")
	screen._starter_status(&"imbuement")
	screen._render()
	t.check(screen.session.documents().size() == 4, "A type-guided addition creates an independent status")
	screen.session.skill.undo()
	t.check(screen.session.documents().size() == 3, "Undo removes unused sidecar from save set")
	screen._render()
	screen._select_path(starter+".reactions[0]")
	screen._copy(screen.records[screen.chosen])
	t.check(status.reactions.size() == 2 and status.reactions[1].key != status.reactions[0].key,"Copied reactions have independent keys")
	screen._load("res://content/skills/charged_attack.tres")
	screen._select_path("Skill.effects[0]")
	screen._copy(screen.records[screen.chosen])
	var doc := screen.session.skill
	var parts: Array = doc.draft.effects
	t.check(parts[0].key == &"impact" and parts[1].key == &"impact_2" and not doc.problems(),"Charged Attack copy validates")
	t.check(doc.undo() and doc.draft.effects.size() == 1 and doc.redo() and doc.draft.effects[1].key == &"impact_2","Copy undo and redo")
	var broken := parts.duplicate()
	broken.insert(1,null)
	doc.edit(doc.draft,&"effects",broken)
	screen._render()
	screen._select_path("Skill.effects[1]")
	t.check(screen.records[screen.chosen].missing and not doc.problems().is_empty(),"Missing row can be selected")
	screen._insert(screen.records[screen.chosen],HealEffect.new)
	screen._render()
	t.check(doc.draft.effects.size() == 3 and doc.draft.effects[1] is HealEffect and doc.draft.effects[2] == parts[1] and not doc.problems(),"Replace in place")
	screen._history(false)
	screen._render()
	screen._remove(screen.records[screen.chosen])
	screen._render()
	t.check(doc.draft.effects == parts and doc.undo() and doc.draft.effects[1] == null and doc.redo() and doc.draft.effects == parts,"Remove missing entry and restore with undo")
	_field_help(t,screen)
	_condition_visibility(t)
	_nested_fields(t,screen)
	_review_links(t,screen)
	_status_controls(t,screen)
	_status_pages(t,screen)
	_combined_status_review(t,screen)
	_status_workflow(t,screen)
	screen.free()

func _status_workflow(t, screen: Screen) -> void:
	var poison: StatusDefinition = Venom.effects[0].on_hit[0].status
	screen._load(poison.resource_path)
	var doc := screen.current_doc
	var status: StatusDefinition = doc.draft
	doc.edit(status,&"duration",status.duration + 3.0)
	var report := Screen.Impact.report(screen.catalog,[doc])
	t.check("skills/venom_strike.tres" in report and "Duration" in report and "Catalog validation passed" in report,"Review registered poison users and changed values " + report.left(180))
	t.check(status.duration == poison.duration + 3.0 and doc.undo(),"Impact review does not mutate drafts or saved definitions")
	t.check(Screen.Impact.rename_problem(doc,"Bad ID",[],screen.catalog,[doc]) != "","Reject malformed status IDs")
	var other := screen.catalog.statuses.filter(func(s): return s.id != status.id)[0] as StatusDefinition
	t.check("already used" in Screen.Impact.rename_problem(doc,other.id,[],screen.catalog,[doc]),"Check registered status IDs before renaming")
	screen._rename_status(doc)
	var dialog := screen.get_child(-1) as ConfirmationDialog
	var field := dialog.find_children("*","LineEdit",true,false)[0] as LineEdit
	field.text = "renamed_poison"
	dialog.confirmed.emit()
	t.check(status.id == &"renamed_poison" and status.resource_path == poison.resource_path and doc.undo() and status.id == poison.id,"Rename with dependency validation preserves file and undo")
	var opened := false
	for button in screen.form.find_children("*","Button",true,false):
		if "skills/venom_strike.tres" in button.text:
			button.pressed.emit()
			opened = true
			break
	t.check(opened and screen.current_doc == screen.session.skill and screen.form.highlighted and screen.form.highlighted.get_child(0).text == "Status","Saved reference selects the applying effect field")
	var dot := DamageOverTimeEffect.new()
	t.check(Screen.Fields.compatible(dot,poison) and not Screen.Fields.compatible(dot,StatusDefinition.new()),"Periodic status filter")
	t.check(Screen.Fields.compatible(GrantEmpowermentEffect.new(),Session.starter_empowerment()) and not Screen.Fields.compatible(GrantEmpowermentEffect.new(),poison),"Empowerment filter")
	t.check(not Screen.Fields.compatible(Session.Stance.new(),poison) and Screen.Fields.compatible(ApplyStatusEffect.new(),poison),"Stance filtering leaves generic applications alone")
	var effect := ApplyStatusEffect.new()
	effect.status = poison
	var parameter := effect.duration_parameter
	parameter.scaling = AttributeScaling.new()
	parameter.scaling.weights = {&"Strength":1.0,&"Magic":0.5}
	var preview := Screen.Fields.ScalingPreview.new()
	screen.add_child(preview)
	preview.setup(effect,parameter,"Duration (s)",{})
	preview.inputs.Strength.value = 3
	var expected := effect.scalable_values()[1].at_ranks({"Strength":3,"Magic":4})
	t.check(preview.chart.series.Magic[4] == expected and preview.chart.ranks.Strength == 3 and parameter.base == -1,"Chart inherits duration and holds the other preview rank fixed")
	preview.free()
	var term := FormulaTerm.new()
	term.scaling_mode = FormulaTerm.ScalingMode.FIXED
	term.scaling = parameter.scaling
	preview = Screen.Fields.ScalingPreview.new()
	screen.add_child(preview)
	preview.setup(null,term,"Coefficient",{})
	t.check(is_equal_approx(preview.chart.series.Strength[3],1.3) and term.coefficient == 1,"Fixed coefficients retain precision without tuning the draft")
	preview.free()

func _combined_status_review(t, screen: Screen) -> void:
	var prefix := "res://.godot/linked-%d-%d-" % [OS.get_process_id(),Time.get_ticks_usec()]
	var session := Session.new()
	session.skill = Session.Document.new(Venom,prefix+"skill.tres")
	var effect: DamageOverTimeEffect = session.skill.draft.effects[0].on_hit[0]
	var status := Session.Document.new(effect.status,prefix+"status.tres")
	t.check(not Session.Store.save([status]),"Isolate linked status on disk")
	session.skill.edit(effect,&"status",load(status.path))
	session.statuses.append(status)
	t.check(not Session.Store.save(session.documents()),"Save unregistered consumer fixture")
	var before := FileAccess.get_sha256(status.path)
	var empty: Array[StatusBehavior] = []
	status.edit(status.draft,&"behaviors",empty)
	screen.session = session
	screen._activate()
	var links := screen.review_links.filter(func(link): return link.path == "$.effects[0].on_hit[0].status")
	t.check(not session.skill.dirty() and links.size() == 1 and not screen.summary.get_parsed_text().contains("Shared file"),"Clean applying skill reports the invalid combination at its editable picker")
	if links:
		screen.summary.meta_clicked.emit(links[0])
		t.check(screen.current_doc == session.skill and screen.form.highlighted.get_child(0).text == "Status","Combined error selects the applying effect's status picker")
	t.check(session.snapshot(prefix+"lab.tres") and not FileAccess.file_exists(prefix+"lab.tres"),"Invalid combination cannot enter the VFX Lab")
	var failed := Session.Store.save(session.documents())
	t.check("Expected a periodic damage status" in str(failed) and FileAccess.get_sha256(status.path) == before,"Clean consumer blocks incompatible edits to unregistered status")
	status.undo()
	screen._render()
	t.check(not screen.review_links and not session.dirty(),"Undo restores valid combined preview")
	DirAccess.remove_absolute(session.skill.path)
	DirAccess.remove_absolute(status.path)

	session = Session.new()
	session.folder = "res://.godot/"
	session.create_status("duplicate","First")
	var first := session.primary()
	var second := Session.Document.new(StatusDefinition.flag(&"duplicate"),prefix+"second.tres")
	second.draft.title = "Second"
	session.statuses.append(second)
	var condition := CombatCondition.new()
	condition.value = CombatValue.new()
	condition.value.field = CombatValue.Field.STACKS
	condition.value.status = second.draft
	first.draft.attack_condition = condition
	screen.session = session
	screen._activate()
	t.check(screen.current_doc == first and screen.review_links.size() == 2 and "Duplicate status ID" in screen.summary.get_parsed_text(),"Duplicate IDs reported for both documents")
	for doc in [second,first]:
		screen._select_path(Session.status_key(doc)+".Stacking")
		t.check(screen.current_doc == doc,"Identical IDs select the intended file " + doc.path)
		var targets := screen.review_links.filter(func(link): return link.doc == doc)
		if targets:
			screen.summary.meta_clicked.emit(targets[0])
			t.check(screen.current_doc == doc and screen.form.highlighted.text.begins_with("Status ID"),"Duplicate diagnostic resolves to its own status")
	t.check("Duplicate status ID" in str(Session.Store.save(session.documents())) and not FileAccess.file_exists(second.path),"Duplicate documents cannot overwrite one another")

func _status_controls(t, screen: Screen) -> void:
	screen._load("res://content/statuses/doom.tres")
	t.check(screen.library_mode.selected == 1 and screen.visuals.visible and not screen.visuals.preview.lab.visible,"Standalone status visuals omit skill Lab")
	screen._toggle_visuals()
	screen._filter("stance_dancing")
	t.check(screen.list.item_count > 0 and "stance_dancing.tres" in str(screen.references.get("res://content/statuses/dancing_strike.tres",[])),"Find passive-only status by saved user")
	t.check(screen.start_status("doom","Copy") != "" and screen.start_status("sample_duplicate","Copy",false,true) == "","Reject duplicate ID and duplicate into new status")
	t.check(screen.records.has(screen.session.root_selection()) and not screen.records.has("AI"),"Standalone status execution outline")
	var doc := screen.current_doc
	var menus := []
	for menu in screen.form.find_children("*","OptionButton",true,false):
		if menu.item_count and menu.get_item_text(0) == "Select parameter…": menus.append(menu)
	t.check(menus.size() == 2,"Existing binding and add binding controls")
	if menus.size() == 2:
		menus[1].item_selected.emit(1)
		t.check(doc.draft.description_values.size() == 2 and doc.draft.description_values[1] == doc.draft.reactions[0].effects[0].amount_parameter,"Binding selects the live parameter")
		screen._render()
		screen.summary.meta_clicked.emit(screen.review_links[0])
		t.check(screen.form.highlighted != null and screen.form.highlighted.get_child(0).text == "{1}","Navigate to unused status binding")
		t.check(doc.undo() and doc.problems().is_empty(),"Undo description binding")
	t.check(screen.start_status("sample_grant","Grant",true) == "" and screen.current_doc.draft is EmpowermentDefinition and not screen.current_doc.problems(),"Valid standalone empowerment starter")

func _row_map(form: Control) -> Dictionary:
	var rows := {}
	for box in form.find_children("*","HBoxContainer",true,false):
		if box.get_child_count() and box.get_child(0) is Label: rows[box.get_child(0).text] = box
	return rows

func _status_pages(t, screen: Screen) -> void:
	var doc := screen.current_doc
	var status: EmpowermentDefinition = doc.draft
	var root := screen.session.root_selection()
	screen._select_path(root+".Empowerment")
	var rows := _row_map(screen.form)
	t.check("Scope" in rows and "Uses" in rows and "Value" in rows and "Duration (s)" not in rows,"Dedicated empowerment controls")
	var bonus := status.bonuses[0]
	rows.Value.get_child(-1).pressed.emit()
	screen._render()
	rows = _row_map(screen.form)
	t.check(bonus.percent_parameter.base == 20.0 and "Value (%)" in rows and "Value" not in rows and "Formula" not in rows,"Convert fractional bonus to percentage points")
	var parameter := bonus.percent_parameter
	var scaling := AttributeScaling.new()
	scaling.weights = {&"Magic":1.0}
	doc.edit(parameter,&"scaling",scaling)
	screen._render()
	var charts := screen.form.find_children("*","Control",true,false).filter(func(c): return c is Screen.Fields.ScalingPreview.Chart)
	t.check(charts.size() == 1 and charts[0].series.Magic[5] == 30,"Empowerment percentage chart appears in the scaling form")
	doc.undo()
	screen._render()
	doc.edit(parameter,&"base",35.0)
	screen._render()
	_row_map(screen.form)["Value (%)"].get_child(-1).pressed.emit()
	t.check(not bonus.percent_parameter and is_equal_approx(bonus.value,0.35),"Keep the edited base when returning to fixed")
	t.check(doc.undo() and bonus.percent_parameter == parameter and doc.redo() and not bonus.percent_parameter and is_equal_approx(bonus.value,0.35),"Fixed conversion undo and redo")
	screen._select_path(root+".Presentation")
	screen.form.get_child(-1).pressed.emit()
	t.check(screen.visuals.visible and screen.visuals.target == doc and screen.visuals.field == &"empowered_visual","Presentation opens the empowerment profile")
	screen._toggle_visuals()
	t.check(screen.chosen == root+".Presentation" and screen.current_doc == doc,"Return to the same status page")
	screen._load("res://content/statuses/doom.tres")
	root = screen.session.root_selection()
	doc = screen.current_doc
	screen._select_path(root+".Stacking")
	rows = _row_map(screen.form)
	t.check("Max Stacks" not in rows and "Max Potency" not in rows and "Stacking" in rows,"Refresh hides unused limits")
	rows.Stacking.get_child(1).item_selected.emit(StatusDefinition.Stacking.INDEPENDENT)
	screen._render()
	rows = _row_map(screen.form)
	t.check("Max Stacks" in rows and "At Limit" not in rows and "Exclusive Group" not in rows,"Independent stacks reveal capacity")
	doc.edit(doc.draft,&"max_stacks",3)
	screen._render()
	t.check("At Limit" in _row_map(screen.form),"Bounded stacks expose overflow policy")
	doc.edit(doc.draft,&"stacking",StatusDefinition.Stacking.ADD_POTENCY)
	screen._render()
	rows = _row_map(screen.form)
	t.check("Max Potency" in rows and "Max Duration (s)" in rows and "Max Stacks" in rows and doc.draft.max_stacks == 3,"Merge limits and incompatible capacity retained")
	screen._select_path(root)
	screen.summary.meta_clicked.emit(screen.review_links.filter(func(link): return link.path == "$.max_stacks")[0])
	t.check(screen.chosen == root+".Stacking" and screen.form.highlighted.get_child(0).text == "Max Stacks","Review link routes to stacking page")
	doc.undo()
	screen._select_path(root+".Behaviors")
	_row_map(screen.form).Behaviors.get_child(1).item_selected.emit(1)
	screen._render()
	t.check(doc.draft.behaviors[0] is PeriodicDamageBehavior and "Interval (s)" in _row_map(screen.form),"Periodic behavior has named interval control")
	doc.edit(doc.draft.behaviors[0],&"interval",0.0)
	screen._render()
	screen._select_path(root)
	screen.summary.meta_clicked.emit(screen.review_links.filter(func(link): return link.path == "$.behaviors[0].interval")[0])
	t.check(screen.chosen == root+".Behaviors" and screen.form.highlighted.get_child(0).text == "Interval (s)","Open invalid behavior and highlight interval")
	doc.undo()
	screen._render()
	var entries := screen.form.find_children("*","HFlowContainer",true,false)
	entries[0].get_child(3).pressed.emit()
	screen._render()
	var original: Resource = doc.draft.behaviors[0]
	t.check(doc.draft.behaviors.size() == 2 and doc.draft.behaviors[1] != original,"Copy creates an independent behavior")
	entries = screen.form.find_children("*","HFlowContainer",true,false)
	entries[0].get_child(2).pressed.emit()
	t.check(doc.draft.behaviors[1] == original and doc.undo() and doc.draft.behaviors[0] == original,"Move a behavior and undo without losing identity")
	doc.undo()
	screen._select_path(root+".Stat modifiers")
	_row_map(screen.form)["Stat Modifiers"].get_child(1).pressed.emit()
	screen._render()
	rows = _row_map(screen.form)
	t.check("Priority" not in rows and "Stat" in rows and "Operation" in rows,"Flat modifier hides priority")
	rows.Operation.get_child(1).item_selected.emit(StatusDefinition.Modifier.Operation.OVERRIDE)
	screen._render()
	t.check("Priority" in _row_map(screen.form),"Override priority visible")
	var modifier: StatusDefinition.Modifier = doc.draft.stat_modifiers[0]
	doc.edit(modifier,&"value",42.0)
	doc.edit(modifier,&"priority",3)
	screen._render()
	t.check("Override attack to 42 (priority 3)" in screen.summary.get_parsed_text(),"Preview includes override amount and priority")
	screen._select_path(root+".Attack bonus")
	doc.edit(doc.draft,&"attack_bonus",0.25)
	screen._render()
	_row_map(screen.form)["Attack Bonus"].get_child(-1).pressed.emit()
	screen._render()
	t.check(doc.draft.attack_bonus_parameter.base == 25.0 and "Formula" in _row_map(screen.form),"Conditional attack bonus supports hit formulas")
	screen._select_path(root+".Presentation")
	t.check("Visual" in _row_map(screen.form) and "Empowered Visual" not in _row_map(screen.form),"General status presentation controls")
	screen._select_path(root+".reactions[0]")
	t.check("Self End Only" in _row_map(screen.form) and "Health Threshold" not in _row_map(screen.form),"Reaction form follows the selected hook")
	t.check(load("res://content/statuses/doom.tres").behaviors.is_empty(),"Status form edits stay in the draft")
	screen.start_draft("linked_status_sample","Sample",SkillTypeRegistry.bit(&"imbuement"),false)
	var linked := screen.session.statuses[0]
	screen._select_path(Session.status_key(linked)+".Presentation")
	screen.form.get_child(-1).pressed.emit()
	t.check(screen.visuals.visible and screen.visuals.target == linked and screen.visuals.field == &"visual" and screen.visuals.preview.lab.visible,"Linked presentation opens the correct profile with skill Lab")
	screen._toggle_visuals()
	t.check(screen.current_doc == linked and screen.session.skill != null,"Linked status pages preserve skill context")
	var before := FileAccess.get_sha256(Session.CATALOG)
	screen._register_dialog()
	var dialog := screen.get_child(-1) as ConfirmationDialog
	t.check(dialog and dialog.get_ok_button().disabled,"Registration requires explicit selection")
	if dialog:
		var choices := dialog.find_children("*","CheckBox",true,false)
		t.check(choices.size() == 1 and choices[0].tooltip_text.contains(linked.path),"Only linked unregistered status offered")
		choices[0].button_pressed = true
		t.check(not dialog.get_ok_button().disabled,"Checking a status enables confirmation")
		choices[0].button_pressed = false
		t.check(dialog.get_ok_button().disabled,"Clearing selections disables confirmation")
		dialog.canceled.emit()
		dialog.hide()
	t.check(linked.dirty() and not FileAccess.file_exists(linked.path) and FileAccess.get_sha256(Session.CATALOG) == before,"Cancel preserves all drafts and leaves catalog untouched")

func _guides(form: Control) -> Array:
	return form.find_children("*","MarginContainer",true,false).filter(
		func(guide): return guide.get_child_count() == 1 and guide.get_child(0) is VBoxContainer
	)

func _field_help(t, screen: Screen) -> void:
	var term := FormulaTerm.new()
	term.value = CombatValue.new()
	var doc := Session.Document.new(term)
	var form := Screen.Fields.new()
	form.expanded[str(doc.draft.get_instance_id()) + ".value"] = true
	form.show_node(doc,doc.draft,{"statuses":[],"attributes":[]})
	var seen := []
	for row in form.find_children("*","HBoxContainer",true,false):
		if not row.get_child(0) is Label or row.get_child(0).text != "Field": continue
		var options: OptionButton = row.get_child(1)
		t.check(options.tooltip_text == row.get_child(0).tooltip_text, "Term Field label and selector share help")
		for i in options.item_count:
			doc.draft.value.field = CombatValue.Field.values()[i]
			var tip := options.get_popup().get_item_tooltip(i)
			t.check(tip.length() > 20 and tip not in seen and tip == Screen.Fields.Help.describe(doc.draft.value,&"field"), "Distinct menu and selected help for " + options.get_item_text(i))
			seen.append(tip)
	t.check(seen.size() == CombatValue.Field.size(), "Every formula Field has a dropdown tooltip")
	form.free()
	var scripts := [SkillDefinition, TargetSelector, SkillRule, TargetRanking, CombatCondition, CombatValue,
		StatusQuery, StatusDefinition, StatusDefinition.Modifier, TriggeredReaction, EmpowermentDefinition,
		EmpowermentModifier, PeriodicDamageBehavior, MitigationBehavior, AttributeScaling, ScalableParameter,
		EffectFormula, FormulaTerm, SkillVisual, SkillVisual.Cue, VisualPhase, ProjectileProfile]
	scripts.append_array(screen._scripts("effects", SkillEffect))
	scripts.append_array(screen._scripts("ai", AICondition))
	scripts.append_array(screen._scripts("view/vfx", VisualComponent))
	for script: Script in scripts:
		var node: Resource = script.new()
		for info in node.get_property_list():
			if not (info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and info.usage & PROPERTY_USAGE_STORAGE): continue
			if info.hint == PROPERTY_HINT_ENUM:
				var names := []
				var ids := []
				for entry in info.hint_string.split(","):
					names.append(entry.get_slice(":",0).capitalize())
					ids.append(int(entry.get_slice(":",1)) if ":" in entry else ids.size())
				var hints := Screen.Fields.Options.property(node,info.name,names,ids)
				for i in names.size():
					t.check(hints[i].length() > 12, "Missing choice help %s %s %s" % [script.resource_path,info.name,names[i]])
			var hint := Screen.Fields.Help.describe(node,info.name)
			t.check(hint.length() > 12, "Missing field help for %s.%s" % [script.resource_path,info.name])
	for filter in TriggeredReaction.Condition.keys():
		t.check(Screen.Fields.Options.lookup("conditions",filter).length() > 12,"Event filter help for " + filter)
	var value := StatusQuery.new()
	var filter_doc := Session.Document.new(value)
	var filter_form := Screen.Fields.new()
	filter_form.show_node(filter_doc,filter_doc.draft,{"statuses":[]})
	for box in filter_form.find_children("*","HBoxContainer",true,false):
		if box.get_child(0) is Label and box.get_child(0).text == "Category":
			var menu: OptionButton = box.get_child(1)
			t.check(menu.selected == 0 and menu.tooltip_text.contains("every status category"),"Any maps to category -1")
			menu.item_selected.emit(1)
			t.check(filter_doc.draft.category == 0 and menu.tooltip_text.contains("marker") and filter_doc.undo() and filter_doc.draft.category == -1,"Category help preserves explicit enum values and undo")
	filter_form.free()
	var damage := DamageEffect.new()
	var flat := Screen.Fields.Help.describe(damage,&"amount_parameter")
	damage.weapon_mode = true
	t.check(flat != Screen.Fields.Help.describe(damage,&"amount_parameter"), "Damage help changes with weapon mode")

func _condition_rows(doc: Session.Document) -> Dictionary:
	var form := Screen.Fields.new()
	var key := str(doc.draft.get_instance_id()) + ".condition"
	form.expanded = {key:true, key+".value":true}
	form.show_node(doc,doc.draft,{"statuses":[]})
	var rows := _row_map(form)
	var names := rows.keys()
	return {"form":form,"rows":rows,"names":names}

func _condition_visibility(t) -> void:
	var adapter := CombatConditionAdapter.new()
	adapter.condition = CombatCondition.new()
	adapter.condition.value = CombatValue.new()
	var doc := Session.Document.new(adapter)
	var condition: CombatCondition = doc.draft.condition
	var value := condition.value
	value.query = StatusQuery.new()
	var query := value.query
	var ui := _condition_rows(doc)
	t.check("Threshold" in ui.names and "Children" not in ui.names and "Caster" in ui.names and "Subject" not in ui.names, "AI comparisons show a unit value and threshold")
	t.check("Query" not in ui.names and "Measure" not in ui.names and "Status" not in ui.names,"HP hides query and status inputs")
	var clear: Array = ui.form.find_children("*","Button",true,false).filter(func(b): return b.text.begins_with("Clear inactive"))
	if clear: clear[0].pressed.emit()
	t.check(not value.query and doc.undo() and value.query == query,"Explicit cleanup removes and restores the hidden query")
	for title in ["Test","Threshold","Field","Caster","Value"]:
		var label: Label = ui.rows[title].get_child(0)
		var input: Control = ui.rows[title].get_child(1)
		t.check(label.mouse_filter != Control.MOUSE_FILTER_IGNORE and label.tooltip_text.length() > 12 and label.tooltip_text == input.tooltip_text,"Hover label and control for " + title)
	var test_menu: OptionButton = ui.rows.Test.get_child(1)
	t.check(test_menu.get_popup().get_item_tooltip(CombatCondition.Test.ALL).contains("every child"), "Test menu explains All")
	ui.rows.Field.get_child(1).item_selected.emit(CombatValue.Field.QUERY)
	t.check(ui.rows.Field.get_child(1).tooltip_text.contains("Measure"), "Selected option help updates before rebuild")
	ui.form.free()
	ui = _condition_rows(doc)
	t.check("Query" in ui.names and "Measure" in ui.names and "Status" not in ui.names and ui.names.find("Field") < ui.names.find("Query"), "Query selector reveals query and measure below it")
	ui.form.free()
	t.check(doc.undo() and value.field == CombatValue.Field.HP and value.query == query and doc.redo() and value.query == query,"Undo and redo preserve hidden query")
	for field in [CombatValue.Field.STACKS, CombatValue.Field.SHORTEST, CombatValue.Field.LONGEST]:
		value.field = field
		ui = _condition_rows(doc)
		t.check("Status" in ui.names and "Measure" not in ui.names and "Query" not in ui.names,"Status inputs for " + CombatValue.Field.keys()[field])
		ui.form.free()
	value.field = CombatValue.Field.EVENT_AMOUNT
	ui = _condition_rows(doc)
	t.check("Caster" not in ui.names and "Subject" not in ui.names, "Event amount has no unit selector")
	ui.rows.Test.get_child(1).item_selected.emit(CombatCondition.Test.ALL)
	ui.form.free()
	for test in [CombatCondition.Test.ALL, CombatCondition.Test.ANY, CombatCondition.Test.NOT]:
		t.check(condition.test == test, "Test selection applied")
		ui = _condition_rows(doc)
		t.check("Children" in ui.names and "Value" not in ui.names and "Threshold" not in ui.names and condition.value == value,"Group hides and preserves comparison")
		ui.rows.Test.get_child(1).item_selected.emit(test + 1 if test != CombatCondition.Test.NOT else CombatCondition.Test.AT_LEAST)
		ui.form.free()
	t.check(condition.test == CombatCondition.Test.AT_LEAST and condition.value == value and value.query == query,"Switching back preserves inputs")
	var reaction := TriggeredReaction.new()
	reaction.condition = condition
	var trigger := Session.Document.new(reaction)
	trigger.draft.condition.value.field = CombatValue.Field.HP
	ui = _condition_rows(trigger)
	t.check("Subject" in ui.names and "Caster" in ui.names,"Trigger conditions support explicit subjects")
	ui.form.free()
	trigger.draft.condition.value.subject = TriggeredReaction.Role.OWNER
	ui = _condition_rows(trigger)
	t.check("Subject" in ui.names and "Caster" not in ui.names,"An explicit subject overrides caster selection")
	ui.form.free()

func _nested_fields(t, screen: Screen) -> void:
	var adapter := CombatConditionAdapter.new()
	adapter.condition = CombatCondition.new()
	adapter.condition.test = CombatCondition.Test.ALL
	adapter.condition.children = [CombatCondition.new(), CombatCondition.new()]
	var rule := screen.session.rule
	rule.draft.conditions.assign([adapter])
	screen._render()
	var path := "$.conditions[0].condition.children[0].value"
	var matches := screen.review_links.filter(func(link): return link.path == path)
	t.check(matches.size() == 1, "Nested AI condition has a Value link")
	if not matches: return
	screen.summary.meta_clicked.emit(matches[0])
	var panel := screen.form
	var target := panel.highlighted
	t.check(target and target.get_child(0).text == "Value", "Validation selects the actual nested row")
	if not target: return
	var branch := target.get_parent().get_parent()
	var guides := _guides(panel)
	t.check(guides.size() == 3 and branch == guides.back(), "Condition, children list and expanded child have separate guides")
	for guide in guides:
		t.check(guide.get_theme_constant("margin_left") == roundi(24 * panel.scale_factor), "Guide reserves the scaled gutter")
	var entries := branch.get_parent()
	# Simulate sorted positions in this synchronous test.
	entries.position.x = 24
	entries.get_child(0).size.y = 32
	entries.get_child(-1).position.y = 120
	entries.get_child(-1).size.y = 32
	var lines := Screen.Fields.guide_segments(entries)
	t.check(lines == PackedVector2Array([Vector2(12,16),Vector2(24,16),Vector2(12,136),Vector2(24,136),Vector2(12,0),Vector2(12,136)]), "Centered trunk joins direct rows only and ends at the last child")
	var sibling := entries.get_child(-1)
	t.check(sibling.get_child(0).text == "Children 2" and not branch.is_ancestor_of(sibling), "Child guide stops before its next sibling")
	entries.get_child(0).get_child(0).pressed.emit()
	screen._render()
	t.check(_guides(screen.form).size() == 2, "Collapsing a child removes its guide only")
	# A comparison cannot own children, but each child can still be checked.
	var parent := adapter.condition
	var child: CombatCondition = parent.children[0]
	parent.children.resize(1)
	parent.test = CombatCondition.Test.AT_LEAST
	child.value = CombatValue.new()
	var prefix := "$.conditions[0].condition"
	t.check(child.valid() and not parent.valid() and rule.problems()[0].paths == [prefix+".test",prefix+".children",prefix+".value"], "HP >= 1 needs neither Query nor Status. Only the parent is invalid")
	child.value.field = CombatValue.Field.STACKS
	screen._render()
	var status_path := prefix+".children[0].value.status"
	var links := screen.review_links.filter(func(link): return link.path == status_path)
	t.check(links.size() == 1, "Invalid comparison parent does not hide a child's missing Status")
	if links:
		screen.summary.meta_clicked.emit(links[0])
		t.check(screen.form.highlighted and screen.form.highlighted.get_child(0).text == "Status", "Nested status link opens the affected field")
	parent.test = CombatCondition.Test.NOT
	parent.children.append(CombatCondition.new())
	var paths: Array = rule.problems()[0].paths
	t.check(paths.has(prefix+".children") and paths.has(status_path) and paths.has(prefix+".children[1].value"), "Invalid NOT count still reports both invalid children")
	parent.test = CombatCondition.Test.ALL
	parent.children.resize(1)
	child.value.field = CombatValue.Field.HP
	t.check(rule.problems().is_empty(), "Grouping a valid HP check clears all AI errors")

func _review_links(t, screen: Screen) -> void:
	screen.start_draft("test_power_strike","Power Strike",SkillTypeRegistry.bit(&"attack"),false)
	var doc := screen.session.skill
	var hit: HitEffect = doc.draft.effects[0]
	var amount: ScalableParameter = hit.hit.amount_parameter
	var formula := EffectFormula.new()
	doc.edit(amount,&"formula",formula)
	screen._render()
	var path := "$.effects[0].hit.amount_parameter.formula.terms"
	var review := screen.summary.get_parsed_text()
	t.check(review.contains(path) and review.contains("Weapon damage (%) → Scaling → Formula → Terms") and review.contains("base amount"),"Actionable formula path " + review)
	var link: Dictionary = screen.review_links[0]
	var revision := doc.revision
	screen.summary.meta_clicked.emit(link)
	t.check(screen.chosen == "Skill.effects[0].hit.value" and screen.form.highlighted and screen.form.highlighted.get_child(0).text == "Terms" and revision == doc.revision,"Navigate into producer and expand formula without edits")
	t.check(_guides(screen.form).size() == 2, "Scaling and formula have distinct guides")
	var term := FormulaTerm.new()
	formula.terms.append(term)
	screen._render()
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(screen.form.highlighted.get_child(0).text == "Value" and screen.review_links[0].path == path+"[0].value","Expand through indexed term to missing Value")
	t.check(screen.review_links.size() == 1 and screen.session.rule.problems().is_empty(),"Rule does not repeat the skill's missing term Value")
	# A direct Damage effect and a genuine AI issue must route independently.
	doc.draft.effects[0] = hit.hit
	var preference: TargetRanking = screen.session.rule.draft.rankings[0]
	var original_kind := preference.kind
	preference.kind = TargetRanking.Kind.MISSING_STATUS
	screen._render()
	var review_text := screen.summary.get_parsed_text()
	t.check(screen.review_links.size() == 2 and not review_text.contains("$.skill.effects") and not review_text.contains("Shared file"),"Review contains only the owning skill and ranking paths")
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(screen.chosen == "Skill.effects[0]" and screen.form.highlighted.get_child(0).text == "Value","Direct weapon damage link opens the missing Value")
	screen.summary.meta_clicked.emit(screen.review_links[1])
	t.check(screen.chosen == "AI.rankings[0]" and screen.form.highlighted and screen.form.highlighted.get_child(0).text == "Status","Skill error does not mask an independent ranking problem")
	preference.kind = original_kind
	doc.draft.effects[0] = hit
	formula.terms.clear()
	var moved: Array[SkillEffect] = [HealEffect.new(),hit]
	doc.edit(doc.draft,&"effects",moved)
	screen.summary.meta_clicked.emit(link)
	t.check(screen.review_links[0].path == path.replace("[0]","[1]"),"Stale link refreshes after reorder")
	doc.undo()
	screen._render()
	t.check(screen.review_links[0].path == path,"Undo restores original occurrence")
	doc.redo()
	screen._render()
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(screen.chosen == "Skill.effects[1].hit.value","Redo follows moved occurrence")
	doc.edit(amount,&"formula",null)
	var phase := VisualPhase.new()
	var ring := RingEffect.new()
	ring.key = &"same"
	phase.components = [ring,ring.duplicate()]
	doc.edit(doc.draft.visual,&"impact",phase)
	screen._render()
	t.check(screen.review_links.size() == 2,"Both component keys have links")
	for i in 2:
		var selected: Dictionary = screen.review_links[i]
		screen.summary.meta_clicked.emit(selected)
		t.check(screen.visuals.visible and screen.visuals.index == i and screen.visuals.form.highlighted.get_child(0).text == "Key","Focus component key %d" % i)
	var stale: Dictionary = screen.review_links[1]
	doc.edit(phase,&"components",[ring] as Array[VisualComponent])
	screen.summary.meta_clicked.emit(stale)
	t.check(screen.review_links.is_empty(),"Removed duplicate invalidates links")
	var cue := SkillVisual.Cue.new()
	doc.draft.visual.cues.append(cue)
	screen._render()
	t.check(screen.review_links.size() == 2,"Incomplete cue links both response choices")
	screen.summary.meta_clicked.emit(screen.review_links[1])
	t.check(screen.visuals.focus == screen.visuals.CUES and screen.visuals.form.highlighted.get_child(0).text == "Audio family","Focus cue audio")
	cue.visual = SkillVisual.new()
	cue.visual.impact = phase
	ring.radius = -2.0
	doc.draft.visual.impact = null
	screen._render()
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(screen.visuals.response == 0 and screen.visuals.form.highlighted.get_child(0).text == "Radius","Open local response component")
	ring.radius = 10.0
	var ranking: TargetRanking = screen.session.rule.draft.rankings[0]
	ranking.kind = TargetRanking.Kind.MISSING_STATUS
	screen._render()
	screen.summary.meta_clicked.emit(screen.review_links[0])
	t.check(not screen.visuals.visible and screen.chosen == "AI.rankings[0]" and screen.form.highlighted.get_child(0).text == "Status","Switch back to AI ranking")
	ranking.kind = TargetRanking.Kind.FASTEST_WEAPON
	screen._toggle_visuals()
	var conflict := "res://.godot/workbench-conflict-%s.tres" % Time.get_ticks_usec()
	doc.path = conflict
	var file := FileAccess.open(conflict, FileAccess.WRITE)
	file.store_string("changed")
	file.close()
	screen._save([conflict])
	t.check(screen.summary.visible and screen.summary.get_parsed_text().contains(conflict) and screen.summary.get_parsed_text().contains("compare") and FileAccess.get_file_as_string(conflict) == "changed","Conflict visible in Visuals and file untouched")
	DirAccess.remove_absolute(conflict)
