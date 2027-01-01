extends RefCounted

const Stats = preload("res://combat/simulation/stat_resolver.gd")
const Rows = preload("res://party/attribute_rows.gd")
const SkillStats = preload("res://party/skill_stats.gd")


static func status_info(effect: StatusInstance, count: int, potency: int, visual: SkillVisual) -> Dictionary:
	var data := effect.definition
	var parts := PackedStringArray()
	if data.description:
		parts.append(data.description.format({"potency":potency,"duration":str(float(effect.duration_ticks)/BattleState.HZ)}))
	for behavior in data.behaviors:
		if behavior is MitigationBehavior:
			var target := "the next hit" if behavior.consume else "each hit"
			parts.append("Blocks up to %d damage from %s." % [potency,target])
		elif behavior is PeriodicDamageBehavior:
			var interval := "second" if behavior.interval == 1 else "%s seconds" % str(behavior.interval)
			var total := " in total" if count > 1 else ""
			parts.append("Deals %d damage per second%s. Ticks every %s." % [potency,total,interval])
	if data.stacking_text():
		parts.append("Potency %d. %s" % [potency,data.stacking_text()])
	var modifiers := data.modifier_summary(count)
	if modifiers:
		parts.append(modifiers)
		if count > 1:
			var per_stack := data.modifier_summary(1,false)
			if per_stack: parts.append("Per stack  ·  " + per_stack)
	if data.show_synergies:
		for skill in preload("res://content/catalog.tres").skills:
			for link in skill.links():
				if link.status.id == data.id and link.kind != SkillEffect.Relation.PRODUCES:
					parts.append("%s %s %s." % [skill.title,SkillEffect.RELATIONS[link.kind],data.title])
	var kind := String(StatusDefinition.Category.keys()[data.category]).capitalize()
	if count > 1: kind += "  ·  %d stacks" % count
	return {"kind":kind,"title":data.title,"body":"\n".join(parts),"icon":visual.duplicate()}


## Capture strings only. Rebuilding a loadout cannot change a pinned comparison.
static func describe(skill: SkillDefinition, hero: CombatantDefinition, rule: SkillRule, manual: bool, owner := "", stats: Stats = null, preview: ActionEligibility = null) -> Dictionary:
	if hero and not stats: stats = Stats.new(hero)
	var costs := PackedStringArray()
	var energy := preview.energy if preview else skill.energy_cost
	var adrenaline := preview.adrenaline if preview else skill.adrenaline_cost
	if skill.energy_cost_parameter.formula:
		energy = skill.energy_cost
		costs.append("%s energy" % skill.energy_cost_parameter.base + skill.energy_cost_parameter.rule_text())
	elif energy: costs.append("%d energy" % energy)
	if not skill.energy_cost_parameter.formula and preview and preview.modifiers and preview.modifiers.energy_refund(energy):
		costs.append("%d returned on completion" % preview.modifiers.energy_refund(energy))
	if skill.adrenaline_cost_parameter.formula:
		adrenaline = skill.adrenaline_cost
		costs.append("%s adrenaline" % skill.adrenaline_cost_parameter.base + skill.adrenaline_cost_parameter.rule_text())
	elif adrenaline: costs.append("%d adrenaline" % adrenaline)
	if costs.is_empty():
		costs.append("Free")
	var activation: String
	if skill.cast_time_parameter.formula:
		activation = "%.2fs" % skill.cast_time + skill.cast_time_parameter.rule_text()
	elif preview:
		activation = "%.2fs" % preview.duration
	elif not hero and skill.timing == SkillDefinition.Timing.WEAPON:
		if skill.weapon:
			var wielder := CombatantDefinition.new()
			wielder.weapon = skill.weapon
			activation = "%.2fs" % skill.duration(wielder)
		else:
			activation = "Weapon × %.2f" % (1./skill.weapon_speed)
	else:
		activation = "%.2fs" % (stats.activation_time(skill) if stats else (skill.cast_time if skill.timing == SkillDefinition.Timing.CAST else 0.))
	costs.append(activation+" activation")
	var timing := "%.2fs cooldown%s  ·  %.2fs recovery" % [skill.cooldown,skill.cooldown_parameter.rule_text(),skill.aftercast]
	var metrics := {"type":SkillStats.kind(skill),"Energy":energy,"Adrenaline":adrenaline,
		"Activation":activation,"Recovery":skill.aftercast,"Cooldown":skill.cooldown}
	var requirements: String = skill.profession.title if skill.profession else "Shared"
	if skill.weapon:
		requirements += "  ·  " + skill.weapon.title
	var extra := owner if owner else "Available in the party pool"
	if owner:
		extra += "  ·  Manual only" if manual else "  ·  Auto or manual"
	var glossary := PackedStringArray()
	for effect in skill.effects:
		if effect.glossary(): glossary.append(effect.glossary())
	for link in skill.links():
		var status := link.status.title
		match link.kind:
			SkillEffect.Relation.PRODUCES: glossary.append("Applies %s to the target." % status)
			SkillEffect.Relation.EXPLOITS: glossary.append("Uses %s without removing it." % status)
			SkillEffect.Relation.CONSUMES: glossary.append("Consumes %s for an additional effect." % status)
	if hero and (not skill.profession or not hero.primary or hero.primary.id != skill.profession.id):
		requirements = hero.title + "  /  " + requirements
	return {"kind":requirements, "title":skill.title, "icon":skill.visual.duplicate(),
		"metrics":metrics,"cost":"  ·  ".join(costs) + "\n" + timing, "body":summary(skill,rule,stats,preview), "traits":Rows.description(skill),
		"extra":extra,"glossary":"\n".join(glossary)}


static func summary(skill: SkillDefinition, rule: SkillRule, stats: Stats = null, preview: ActionEligibility = null) -> String:
	var parts := PackedStringArray()
	if skill.activation_requirement: parts.append("Requires " + skill.activation_requirement.describe())
	if rule and rule.describe(): parts.append(rule.describe())
	for effect in skill.effects:
		var detail := effect.describe_for(stats.attack_value()) if stats else effect.describe()
		if preview and not preview.modifiers.matches.is_empty():
			detail = effect.preview_text(stats.attack_value(),preview.modifiers)
		if detail: parts.append(detail)
	for link in skill.links():
		parts.append("%s %s" % [String(SkillEffect.RELATIONS[link.kind]).capitalize(),link.status.title])
	if not skill.targeting.label(skill.targets_ally).is_empty():
		parts.append(skill.targeting.label(skill.targets_ally))
	return "  ·  ".join(parts)
