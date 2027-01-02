@tool
extends SceneTree
## Run through audit_editor_compatibility.ps1 to check the script log as well.
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

var rows := PackedStringArray()
var failures := 0
var ring_radius := 0.0

func _initialize() -> void:
	print("AUDIT editor=", Engine.is_editor_hint())
	var catalog: ContentCatalog = load("res://content/catalog.tres")
	record(catalog.resource_path, catalog.validate(), [])
	for skill in catalog.skills:
		check_skill(skill)
	for status in catalog.statuses:
		check_status(status)
	for rule in catalog.collectibles:
		check_rule(rule)
	for file in DirAccess.get_files_at("res://content/visuals"):
		if file.ends_with(".tres"):
			check_visual(load("res://content/visuals/" + file))
	var complete := round_trip() and sample_visuals() and check_boundaries()
	complete = preload("res://tests/workbench_test.gd").new().run(self) == true and complete and checks > 0
	print("AUDIT workbench checks=", checks)
	complete = preload("res://tests/enemy_editor_test.gd").new().run(self,false) == true and complete
	print("AUDIT including enemy editor=", checks)
	complete = preload("res://tests/skill_editor_test.gd").new().run(self, false) == true and complete
	print("AUDIT including skill editor models=", checks)
	complete = preload("res://tests/vfx_editor_test.gd").new().run(self, false) == true and complete
	complete = preload("res://tests/vfx_timeline_test.gd").new().run(self, false) == true and complete
	print("AUDIT including VFX editor models=", checks)
	print("AUDIT rows=", rows.size(), " hash=", "\n".join(rows).sha256_text(), " issues=", failures, " samples=", complete)
	quit(0 if complete and failures == 0 else 1)

func record(path: String, errors: PackedStringArray, data: Array) -> void:
	if errors:
		failures += 1
		print("INVALID ", path, errors)
	rows.append(path + " " + str(data))

func check_skill(skill: SkillDefinition) -> void:
	var data := [skill.gameplay_tags(), skill.scaling_description()]
	for effect in skill.occurrences():
		data.append(effect.describe())
	record(skill.resource_path, skill.validate(), data)

func check_status(status: StatusDefinition) -> void:
	record(status.resource_path, status.validate(), [status.description, status.modifier_summary()])

func check_rule(rule: SkillRule) -> void:
	var errors := PackedStringArray()
	for condition in rule.conditions:
		errors.append_array(condition.validate())
	record(rule.resource_path, errors, [rule.describe()])

func check_visual(style: SkillVisual) -> void:
	var data := []
	for phase: VisualPhase in [style.casting, style.projectile, style.impact, style.persistent]:
		if phase:
			data.append(phase.lifetime(30))
			for part in phase.components:
				data.append(part.get_script().resource_path)
	record(style.resource_path, style.validate(), data)

func round_trip() -> bool:
	var draft := SkillDefinition.new()
	var group := HitEffect.new()
	group.hit = DamageEffect.new()
	var heal := HealEffect.new()
	heal.basis = HealEffect.HealBasis.HIT_DAMAGE_PERCENT
	heal.amount = 25
	group.on_damage_self.append(heal)
	var dot := DamageOverTimeEffect.new()
	dot.status = load("res://content/statuses/poison.tres")
	group.on_hit.append(dot)
	draft.effects.append(group)
	draft.effects.append(group)
	draft.id = &"audit"
	draft.title = "Audit"
	draft.visual = load("res://content/visuals/fireball.tres")
	var path := "res://.godot/phase1-draft.tres"
	if ResourceSaver.save(draft, path) != OK: return false
	var copy := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SkillDefinition
	var first := copy.effects[0] as HitEffect
	print("AUDIT reload ", copy.validate(), " ", first.describe())
	return copy.validate().is_empty() and first == copy.effects[1] and first.on_hit[0].status == dot.status and first.on_damage_self[0].amount == 25 and copy.visual == draft.visual

func _ring(_point, radius, _color, _width, _squash) -> void:
	ring_radius = radius

func sample_visuals() -> bool:
	var ctx := VisualEffectContext.new()
	ctx.duration = 20
	ctx.elapsed = 10
	var ring := RingEffect.new()
	var t := ring.progress(ctx)
	ring.paint(self, ctx, t, ring.tint(ctx, t))
	var style: SkillVisual = load("res://content/visuals/fireball.tres")
	ctx.trail.resize(style.projectile.samples)
	ctx.target = Vector2(200, 0)
	style.projectile.trace(ctx, 0.5, true)
	print("AUDIT ring=", ring_radius, " projectile=", ctx.point)
	return t == 0.5 and ring_radius > 0 and ctx.point.x == 100

func check_boundaries() -> bool:
	var skill: SkillDefinition = load("res://content/skills/weapon_of_justice.tres")
	var source: ApplyStatusEffect = skill.effects[0]
	var base_duration := source.duration_override
	var scaled := skill.prepared({&"Valor": 4})
	var application: ApplyStatusEffect = scaled.effects[0]
	var hit := HitEffect.new()
	var phase := VisualPhase.new()
	phase.components.append(TrailEffect.new())
	print("AUDIT prepared duration=", application.duration_override)
	return application.duration_override == 16.0 and source.duration_override == base_duration and not hit.validate().is_empty() and not phase.valid()
