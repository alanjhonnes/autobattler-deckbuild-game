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
	_convert(t)
	_round_trip(t)
	if exercise_controls: _screen(t)
	return true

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
		dialogs[0].confirmed.emit()
		t.check(screen.session.skill.draft.timing == SkillDefinition.Timing.INSTANT, "Confirm conversion")
	t.check(screen.start_draft("demo_weapon", "Demo Weapon", SkillTypeRegistry.bit(&"imbuement"), false).is_empty(), "Open the imbuement starter")
	screen._select_path("Status demo_weapon.reactions")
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
	screen.free()
